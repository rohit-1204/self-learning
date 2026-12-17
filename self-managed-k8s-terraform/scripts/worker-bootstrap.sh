#!/usr/bin/env bash
set -Eeuo pipefail
exec > >(tee -a /var/log/k8s-worker-bootstrap.log | logger -t k8s-worker-bootstrap -s 2>/dev/console) 2>&1

AWS_REGION="__AWS_REGION__"
JOIN_BUCKET="__JOIN_BUCKET__"
JOIN_OBJECT_KEY="__JOIN_OBJECT_KEY__"
KUBERNETES_VERSION="__KUBERNETES_VERSION__"

log() { echo "[$(date -Is)] $*"; }
log "Starting worker bootstrap"

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y ca-certificates curl gpg apt-transport-https containerd socat conntrack ipset jq unzip snapd

# Enable Session Manager access for troubleshooting worker bootstrap failures.
snap install amazon-ssm-agent --classic || true
systemctl enable --now snap.amazon-ssm-agent.amazon-ssm-agent.service || true

if ! command -v aws >/dev/null 2>&1 || ! aws --version 2>&1 | grep -q 'aws-cli/2'; then
  curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
  rm -rf /tmp/aws
  unzip -q /tmp/awscliv2.zip -d /tmp
  /tmp/aws/install --update
  rm -rf /tmp/aws /tmp/awscliv2.zip
fi

swapoff -a
sed -i '/\sswap\s/s/^/#/' /etc/fstab
cat >/etc/modules-load.d/k8s.conf <<'MODULES'
overlay
br_netfilter
MODULES
modprobe overlay
modprobe br_netfilter
cat >/etc/sysctl.d/99-kubernetes-cri.conf <<'SYSCTL'
net.bridge.bridge-nf-call-iptables = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward = 1
SYSCTL
sysctl --system

mkdir -p /etc/containerd
containerd config default >/etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

KUBERNETES_MINOR="${KUBERNETES_VERSION%.*}"
install -m 0755 -d /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/v${KUBERNETES_MINOR}/deb/Release.key" | gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
chmod 0644 /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v${KUBERNETES_MINOR}/deb/ /" >/etc/apt/sources.list.d/kubernetes.list
apt-get update -y
KUBE_PKG_VERSION="$(apt-cache madison kubeadm | awk -v ver="${KUBERNETES_VERSION}" '$3 ~ "^" ver "-" {print $3; exit}')"
if [ -z "${KUBE_PKG_VERSION}" ]; then
  log "ERROR: Kubernetes package ${KUBERNETES_VERSION} is not available in the configured v${KUBERNETES_MINOR} repository"
  exit 1
fi
apt-get install -y "kubelet=${KUBE_PKG_VERSION}" "kubeadm=${KUBE_PKG_VERSION}" "kubectl=${KUBE_PKG_VERSION}"
apt-mark hold kubelet kubeadm kubectl
systemctl enable --now kubelet

IMDS_TOKEN=$(curl -fsS -X PUT 'http://169.254.169.254/latest/api/token' -H 'X-aws-ec2-metadata-token-ttl-seconds: 21600')
INSTANCE_ID=$(curl -fsS -H "X-aws-ec2-metadata-token: ${IMDS_TOKEN}" http://169.254.169.254/latest/meta-data/instance-id)
hostnamectl set-hostname "${INSTANCE_ID}"

log "Waiting for a current short-lived kubeadm join configuration in S3"
JOIN_CONFIG=/run/kubeadm-join.yaml
for attempt in $(seq 1 120); do
  if aws s3 cp "s3://${JOIN_BUCKET}/${JOIN_OBJECT_KEY}" "${JOIN_CONFIG}.template" --region "${AWS_REGION}" --only-show-errors; then
    break
  fi
  sleep 15
done

if [ ! -s "${JOIN_CONFIG}.template" ]; then
  log "ERROR: unable to download join configuration after 30 minutes; shutting down so the ASG can replace this instance"
  shutdown -h now
  exit 1
fi

sed "s/__NODE_NAME__/${INSTANCE_ID}/g" "${JOIN_CONFIG}.template" >"${JOIN_CONFIG}"
rm -f "${JOIN_CONFIG}.template"

log "Joining Kubernetes cluster as ${INSTANCE_ID}"
if ! kubeadm join --config="${JOIN_CONFIG}"; then
  log "ERROR: kubeadm join failed; shutting down so the ASG can replace this instance"
  shutdown -h now
  exit 1
fi
rm -f "${JOIN_CONFIG}"
log "Worker ${INSTANCE_ID} joined. The AWS Cloud Controller Manager will initialize its Node metadata."
