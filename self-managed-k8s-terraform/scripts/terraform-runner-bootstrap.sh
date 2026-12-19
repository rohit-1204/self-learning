#!/usr/bin/env bash
set -Eeuo pipefail
exec > >(tee -a /var/log/terraform-runner-bootstrap.log | logger -t terraform-runner -s 2>/dev/console) 2>&1

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y ca-certificates curl unzip jq git gnupg lsb-release snapd

# AWS CLI v2
curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
unzip -q /tmp/awscliv2.zip -d /tmp
/tmp/aws/install --update
rm -rf /tmp/aws /tmp/awscliv2.zip

# Terraform 1.17.3; verify the downloaded archive against HashiCorp's published checksum file.
TF_VERSION="1.17.3"
cd /tmp
curl -fsSLO "https://releases.hashicorp.com/terraform/${TF_VERSION}/terraform_${TF_VERSION}_linux_amd64.zip"
curl -fsSLO "https://releases.hashicorp.com/terraform/${TF_VERSION}/terraform_${TF_VERSION}_SHA256SUMS"
grep "terraform_${TF_VERSION}_linux_amd64.zip" "terraform_${TF_VERSION}_SHA256SUMS" | sha256sum -c -
unzip -o "terraform_${TF_VERSION}_linux_amd64.zip" -d /usr/local/bin
chmod 0755 /usr/local/bin/terraform
rm -f "/tmp/terraform_${TF_VERSION}_linux_amd64.zip" "/tmp/terraform_${TF_VERSION}_SHA256SUMS"

# Ubuntu's SSM agent snap lets you use Session Manager without opening SSH to this machine.
snap install amazon-ssm-agent --classic || true
systemctl enable --now snap.amazon-ssm-agent.amazon-ssm-agent.service || true

cat >/etc/motd <<'MOTD'
Terraform learning workstation
- Terraform and AWS CLI v2 are installed.
- This EC2 role grants SSM access only, not permission to create AWS resources.
- Authenticate with your organization's AWS IAM Identity Center / AWS SSO profile.
- Never save long-lived AWS access keys on this machine.
MOTD
