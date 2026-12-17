#!/usr/bin/env bash
set -Eeuo pipefail
exec > >(tee -a /var/log/k8s-bootstrap.log | logger -t k8s-bootstrap -s 2>/dev/console) 2>&1

AWS_REGION="__AWS_REGION__"
JOIN_BUCKET="__JOIN_BUCKET__"
JOIN_OBJECT_KEY="__JOIN_OBJECT_KEY__"
CLUSTER_NAME="__CLUSTER_NAME__"
CP_PRIVATE_IP="__CONTROL_PLANE_PRIVATE_IP__"
CP_PUBLIC_IP="__CONTROL_PLANE_PUBLIC_IP__"
KUBERNETES_VERSION="__KUBERNETES_VERSION__"
CA_VERSION="__CA_VERSION__"
CCM_VERSION="__CCM_VERSION__"
FLANNEL_VERSION="__FLANNEL_VERSION__"

log() { echo "[$(date -Is)] $*"; }

log "Starting control-plane bootstrap for ${CLUSTER_NAME}"

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y ca-certificates curl gpg apt-transport-https containerd socat conntrack ipset jq git unzip openssl cron

# Install AWS CLI v2. The EC2 instance profile supplies credentials; no access keys are stored.
if ! command -v aws >/dev/null 2>&1 || ! aws --version 2>&1 | grep -q 'aws-cli/2'; then
  curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
  rm -rf /tmp/aws
  unzip -q /tmp/awscliv2.zip -d /tmp
  /tmp/aws/install --update
  rm -rf /tmp/aws /tmp/awscliv2.zip
fi

# Disable swap and configure kernel networking for Kubernetes.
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

# Configure containerd to use systemd cgroups.
mkdir -p /etc/containerd
containerd config default >/etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

# Install the Kubernetes apt repository for the configured minor version.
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

# AWS Cloud Provider supports resource-based node names such as i-0123456789abcdef0.
IMDS_TOKEN=$(curl -fsS -X PUT 'http://169.254.169.254/latest/api/token' -H 'X-aws-ec2-metadata-token-ttl-seconds: 21600')
INSTANCE_ID=$(curl -fsS -H "X-aws-ec2-metadata-token: ${IMDS_TOKEN}" http://169.254.169.254/latest/meta-data/instance-id)
hostnamectl set-hostname "${INSTANCE_ID}"

cat >/root/kubeadm-init.yaml <<EOF_INIT
apiVersion: kubeadm.k8s.io/v1beta4
kind: InitConfiguration
localAPIEndpoint:
  advertiseAddress: ${CP_PRIVATE_IP}
  bindPort: 6443
nodeRegistration:
  name: ${INSTANCE_ID}
  criSocket: unix:///run/containerd/containerd.sock
  kubeletExtraArgs:
    - name: cloud-provider
      value: external
---
apiVersion: kubeadm.k8s.io/v1beta4
kind: ClusterConfiguration
clusterName: ${CLUSTER_NAME}
kubernetesVersion: v${KUBERNETES_VERSION}
controlPlaneEndpoint: "${CP_PRIVATE_IP}:6443"
networking:
  podSubnet: 10.244.0.0/16
apiServer:
  certSANs:
    - ${CP_PRIVATE_IP}
    - ${CP_PUBLIC_IP}
controllerManager:
  extraArgs:
    - name: cloud-provider
      value: external
EOF_INIT

log "Initializing Kubernetes control plane"
kubeadm init --config=/root/kubeadm-init.yaml

mkdir -p /root/.kube /home/ubuntu/.kube
cp /etc/kubernetes/admin.conf /root/.kube/config
cp /etc/kubernetes/admin.conf /home/ubuntu/.kube/config
chown -R ubuntu:ubuntu /home/ubuntu/.kube
export KUBECONFIG=/etc/kubernetes/admin.conf

log "Installing AWS Cloud Controller Manager ${CCM_VERSION}"
# This is the upstream existing-cluster Kustomize example, pinned to the Kubernetes 1.36-compatible release.
kubectl apply -k "github.com/kubernetes/cloud-provider-aws/examples/existing-cluster/base/?ref=v${CCM_VERSION}"

# Flannel owns pod networking in this lab, so the AWS CCM must not create VPC routes.
# Add a control-plane toleration while preserving the external-cloud-provider initialization toleration.
kubectl -n kube-system patch daemonset aws-cloud-controller-manager --type=json -p='[{"op":"add","path":"/spec/template/spec/tolerations/-","value":{"key":"node-role.kubernetes.io/control-plane","operator":"Exists","effect":"NoSchedule"}},{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--configure-cloud-routes=false"}]'
kubectl rollout status daemonset/aws-cloud-controller-manager -n kube-system --timeout=600s

log "Installing Flannel ${FLANNEL_VERSION} CNI"
kubectl apply -f "https://github.com/flannel-io/flannel/releases/download/v${FLANNEL_VERSION}/kube-flannel.yml"
kubectl rollout status daemonset/kube-flannel-ds -n kube-flannel --timeout=600s

log "Waiting for the control-plane Node to become Ready"
for attempt in $(seq 1 120); do
  if kubectl get node "${INSTANCE_ID}" >/dev/null 2>&1 && \
     [ "$(kubectl get node "${INSTANCE_ID}" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}' 2>/dev/null || true)" = "True" ]; then
    break
  fi
  sleep 5
done

if [ "$(kubectl get node "${INSTANCE_ID}" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}' 2>/dev/null || true)" != "True" ]; then
  log "ERROR: control-plane node did not become Ready. Inspect /var/log/k8s-bootstrap.log and kubectl describe node."
  exit 1
fi

# Publish short-lived kubeadm join data to a private encrypted S3 object.
# The token is rotated every 30 minutes and has a 2-hour TTL so ASG nodes launched later can still join.
cat >/usr/local/sbin/publish-kubeadm-join.sh <<'JOIN_SCRIPT'
#!/usr/bin/env bash
set -Eeuo pipefail
AWS_REGION="__AWS_REGION__"
JOIN_BUCKET="__JOIN_BUCKET__"
JOIN_OBJECT_KEY="__JOIN_OBJECT_KEY__"
CP_PRIVATE_IP="__CONTROL_PLANE_PRIVATE_IP__"
TOKEN=$(kubeadm token create --ttl=2h)
CA_HASH=$(openssl x509 -pubkey -in /etc/kubernetes/pki/ca.crt | openssl pkey -pubin -outform DER | openssl dgst -sha256 -hex | awk '{print $2}')
cat >/run/kubeadm-join.yaml <<EOF_JOIN
apiVersion: kubeadm.k8s.io/v1beta4
kind: JoinConfiguration
discovery:
  bootstrapToken:
    token: ${TOKEN}
    apiServerEndpoint: "${CP_PRIVATE_IP}:6443"
    caCertHashes:
      - "sha256:${CA_HASH}"
nodeRegistration:
  name: __NODE_NAME__
  criSocket: unix:///run/containerd/containerd.sock
  kubeletExtraArgs:
    - name: cloud-provider
      value: external
EOF_JOIN
aws s3 cp /run/kubeadm-join.yaml "s3://${JOIN_BUCKET}/${JOIN_OBJECT_KEY}" --region "${AWS_REGION}" --sse AES256
rm -f /run/kubeadm-join.yaml
JOIN_SCRIPT

# Substitute Terraform-provided values into the publisher script.
sed -i \
  -e "s|__AWS_REGION__|${AWS_REGION}|g" \
  -e "s|__JOIN_BUCKET__|${JOIN_BUCKET}|g" \
  -e "s|__JOIN_OBJECT_KEY__|${JOIN_OBJECT_KEY}|g" \
  -e "s|__CONTROL_PLANE_PRIVATE_IP__|${CP_PRIVATE_IP}|g" \
  /usr/local/sbin/publish-kubeadm-join.sh
chmod 0700 /usr/local/sbin/publish-kubeadm-join.sh
/usr/local/sbin/publish-kubeadm-join.sh
cat >/etc/cron.d/kubeadm-join-publisher <<'CRON'
*/30 * * * * root /usr/local/sbin/publish-kubeadm-join.sh >>/var/log/kubeadm-join-publisher.log 2>&1
CRON
chmod 0644 /etc/cron.d/kubeadm-join-publisher
systemctl enable --now cron

log "Installing Cluster Autoscaler ${CA_VERSION}"
curl -fsSL "https://raw.githubusercontent.com/kubernetes/autoscaler/cluster-autoscaler-${CA_VERSION}/cluster-autoscaler/cloudprovider/aws/examples/cluster-autoscaler-autodiscover.yaml" -o /root/cluster-autoscaler.yaml
sed -i "s|<YOUR CLUSTER NAME>|${CLUSTER_NAME}|g" /root/cluster-autoscaler.yaml
sed -i -E "s|image: .*cluster-autoscaler[^[:space:]]*|image: registry.k8s.io/autoscaling/cluster-autoscaler:v${CA_VERSION}|" /root/cluster-autoscaler.yaml
kubectl apply -f /root/cluster-autoscaler.yaml

# Run CA on the control-plane host so it can use this EC2 instance profile.
# IMDSv2 is required and hop limit is 2; hostNetwork keeps metadata access local to the node.
kubectl -n kube-system patch deployment cluster-autoscaler --type=merge -p='{"spec":{"template":{"spec":{"hostNetwork":true,"dnsPolicy":"ClusterFirstWithHostNet","nodeSelector":{"node-role.kubernetes.io/control-plane":""},"tolerations":[{"key":"node-role.kubernetes.io/control-plane","operator":"Exists","effect":"NoSchedule"}]}}}}'
kubectl set env deployment/cluster-autoscaler -n kube-system AWS_REGION="${AWS_REGION}"
kubectl rollout status deployment/cluster-autoscaler -n kube-system --timeout=600s

# Copy the kubeconfig to ubuntu. Its API endpoint is private; use an SSH tunnel or change it to the control-plane EIP from your trusted admin IP.
chown ubuntu:ubuntu /home/ubuntu/.kube/config
chmod 0600 /home/ubuntu/.kube/config

log "Bootstrap complete. Check: kubectl get nodes; kubectl get pods -n kube-system"
