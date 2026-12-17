# Self-managed Kubernetes on AWS EC2 with kubeadm, Terraform and Cluster Autoscaler

This project creates a small learning cluster in AWS `ap-south-1`:

- One Ubuntu 24.04 Kubernetes control-plane EC2 instance, with an Elastic IP.
- Two initial Ubuntu 24.04 worker EC2 instances in an Auto Scaling Group (ASG).
- Worker ASG minimum `2`, initial desired capacity `2`, maximum `4`.
- containerd + kubeadm + kubelet + kubectl.
- Flannel CNI.
- AWS Cloud Controller Manager (CCM) for AWS node metadata and instance initialization.
- Cluster Autoscaler using ASG tag-based discovery.
- A private S3 bucket used to hand short-lived kubeadm join information from the control plane to new ASG workers.
- An optional Linux Terraform workstation EC2 instance (`create_terraform_runner = true`).

> Learning lab only: this uses one control plane, one AZ and public-subnet EC2 instances. It is not highly available and is not a production reference architecture. For production, use multiple control planes behind a stable private endpoint, private worker subnets, NAT or VPC endpoints, multiple AZs, secure workload identity, a managed state backend, backups, and hardened IAM/network controls.

## Version set

The defaults are pinned to a compatible Kubernetes 1.36 line. As of December 18, 2026, Kubernetes 1.38.0 is the newest Kubernetes release, but this lab deliberately uses 1.36.8 because the published Cluster Autoscaler 1.36.2 and AWS Cloud Controller Manager 1.36.1 releases are available for the same minor version. Do not upgrade only one of these components.

| Component | Default |
|---|---:|
| Kubernetes / kubeadm / kubelet / kubectl | 1.36.8 |
| Cluster Autoscaler | 1.36.2 |
| AWS Cloud Controller Manager | 1.36.1 |
| Flannel | 0.28.11 |
| Terraform CLI | 1.17.3 (optional runner only) |
| HashiCorp AWS provider | `~> 6.75` |

Version references: [Kubernetes releases](https://kubernetes.io/releases/), [Cluster Autoscaler releases](https://github.com/kubernetes/autoscaler/releases), [AWS Cloud Provider compatibility](https://kubernetes.github.io/cloud-provider-aws/), [Terraform releases](https://github.com/hashicorp/terraform/releases), and [AWS Terraform provider](https://registry.terraform.io/providers/hashicorp/aws/latest).

Keep the Cluster Autoscaler and AWS cloud-provider minor versions aligned with the Kubernetes minor version. Kubernetes 1.36.8 is selected here because the matching 1.36 releases of Cluster Autoscaler and AWS Cloud Controller Manager are available. Check release pages before changing these pins.

## Architecture and traffic flow

```text
                         Your Windows workstation
                      Terraform + AWS CLI + SSH key
                                  |
                                  | Terraform AWS API calls
                                  v
  AWS VPC 10.40.0.0/16 (single public subnet, one AZ, learning-only)
  +----------------------------------------------------------------+
  |                                                                |
  |  Control plane EC2 (t3.medium)                                  |
  |  - kube-apiserver, scheduler, controller-manager, etcd          |
  |  - AWS Cloud Controller Manager                                 |
  |  - Cluster Autoscaler                                           |
  |  - EC2 instance role                                            |
  |              |                                                 |
  |              | private API: 10.40.1.10:6443                    |
  |              v                                                 |
  |  Worker Auto Scaling Group                                     |
  |  min=2, desired=2, max=4                                       |
  |       +------------------+   +------------------+               |
  |       | Worker EC2 #1    |   | Worker EC2 #2    |               |
  |       | containerd       |   | containerd       |               |
  |       | kubelet          |   | kubelet          |               |
  |       +------------------+   +------------------+               |
  |                                                                |
  |  Private S3 object: short-lived kubeadm join config             |
  +----------------------------------------------------------------+
```

When application Pods cannot be scheduled because of insufficient requested CPU or memory, Cluster Autoscaler increases the worker ASG desired capacity. The ASG launches another EC2 instance. Its user data installs containerd and kubeadm, downloads the current short-lived join config from private S3, and runs `kubeadm join`. The AWS Cloud Controller Manager then initializes that Node's AWS metadata and removes the external-cloud-provider initialization taint.

## Prerequisites

1. An AWS account with permission to create VPC, EC2, EIP, IAM roles/instance profiles, S3, and Auto Scaling resources. The identity running Terraform needs `iam:PassRole` for the roles created by this project.
2. Terraform CLI 1.9 or newer. Terraform 1.17.3 is the current default for the optional workstation.
3. AWS CLI v2 configured on the machine where Terraform will run. Prefer AWS IAM Identity Center / AWS SSO:

   ```powershell
   aws configure sso --profile rohit-lab
   aws sso login --profile rohit-lab
   $env:AWS_PROFILE = "rohit-lab"
   aws sts get-caller-identity
   ```

   Alternatively, use an approved short-lived role credential method. Do not put long-lived access keys in `.tf` files or commit them to Git.
4. An EC2 key pair already created in `ap-south-1`. Download its private `.pem` file and keep it outside this project folder.
5. Your current public IPv4 address in CIDR notation, usually `x.x.x.x/32`.

## Step 1 — Prepare the project on Windows

Extract the ZIP and open PowerShell in the project directory.

Copy the example variables file:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
notepad terraform.tfvars
```

Edit at least these values:

```hcl
aws_region  = "ap-south-1"
project_name = "rohit-k8s-lab"
admin_cidr  = "YOUR_CURRENT_PUBLIC_IP/32"
ec2_key_name = "YOUR_EXISTING_EC2_KEY_PAIR_NAME"
```

For example, if your public IP is `49.12.34.56`, enter `49.12.34.56/32`. Do not use `0.0.0.0/0` for SSH or the Kubernetes API.

Optional Terraform workstation:

```hcl
create_terraform_runner = true
```

The example file enables this extra `t3.small` EC2 instance. It installs Terraform 1.17.3 and AWS CLI v2 and enables Systems Manager access. Its EC2 role grants SSM access only; it does not grant infrastructure-administration rights. To run Terraform from that machine, authenticate with your own AWS SSO permission set. Set this to `false` to skip the extra instance and reduce cost.

## Step 2 — Format, validate and review the Terraform plan

```powershell
terraform fmt -recursive
terraform init
terraform validate
terraform plan -out=tfplan
```

Read the plan. It creates billable resources. Confirm the region, CIDR, EC2 sizes, worker min/max, IAM policies and whether the optional runner is enabled.

Apply:

```powershell
terraform apply tfplan
```

Do not share your `terraform.tfstate`, `.pem` file, SSO cache, or AWS credentials. Keep using the same machine and state directory for this project; the optional runner is a separate Terraform practice workstation unless you configure a shared remote backend.

## Step 3 — Wait for control-plane bootstrap

Terraform waits for EC2/ASG capacity, but it does not guarantee that cloud-init or kubeadm has finished. SSH to the control plane:

```powershell
ssh -i .\YOUR_KEY.pem ubuntu@<CONTROL_PLANE_PUBLIC_IP>
```

On the control-plane EC2:

```bash
sudo tail -f /var/log/k8s-bootstrap.log
```

The bootstrap sequence is:

1. Install containerd and Kubernetes packages.
2. Configure systemd cgroups, kernel modules, sysctl, and disable swap.
3. Set the host name to the EC2 instance ID. AWS Cloud Controller Manager supports resource-based node names such as `i-0123456789abcdef0`.
4. Run `kubeadm init` with external cloud-provider configuration.
5. Install the AWS Cloud Controller Manager from its Kubernetes 1.36-compatible release.
6. Install Flannel CNI.
7. Publish a two-hour kubeadm bootstrap token to one private, encrypted S3 object. A cron job refreshes it every 30 minutes.
8. Install Cluster Autoscaler 1.36.2 and configure ASG tag discovery.

Check the cluster:

```bash
sudo kubectl --kubeconfig=/etc/kubernetes/admin.conf get nodes -o wide
sudo kubectl --kubeconfig=/etc/kubernetes/admin.conf get pods -A
sudo kubectl --kubeconfig=/etc/kubernetes/admin.conf get pods -n kube-system
```

The expected starting capacity is one control-plane Node plus two worker Nodes. Wait until all three are `Ready`.

Bootstrap logs:

```bash
sudo tail -n 100 /var/log/k8s-bootstrap.log
sudo tail -n 100 /var/log/kubeadm-join-publisher.log
sudo journalctl -u cloud-init -n 100 --no-pager
```

## Step 4 — Verify workers joined

On the control plane:

```bash
kubectl get nodes -o wide
kubectl get pods -A
kubectl get ds -n kube-system aws-cloud-controller-manager
kubectl logs -n kube-system -l app=cluster-autoscaler --tail=100
```

The worker nodes should appear with instance-ID node names (`i-...`). If a node is missing, inspect its EC2 system log or connect through SSM/SSH if configured, then read:

```bash
sudo tail -n 200 /var/log/k8s-worker-bootstrap.log
sudo journalctl -u kubelet -n 100 --no-pager
sudo systemctl status containerd kubelet
```

## Step 5 — Copy kubeconfig to Windows

On Windows PowerShell (replace the IP and key path):

```powershell
scp -i .\YOUR_KEY.pem ubuntu@<CONTROL_PLANE_PUBLIC_IP>:/home/ubuntu/.kube/config .\kubeconfig-rohit
```

The kubeconfig copied from the server points to the control plane's private IP. Change only the API server URL to the Elastic IP:

```powershell
(Get-Content .\kubeconfig-rohit) -replace 'https://10.40.1.10:6443', 'https://<CONTROL_PLANE_PUBLIC_IP>:6443' | Set-Content .\kubeconfig-rohit
$env:KUBECONFIG = "$PWD\kubeconfig-rohit"
kubectl get nodes
```

The API server certificate includes both the private IP and the Elastic IP. The security group allows API traffic only from `admin_cidr`.

If you change `control_plane_private_ip` in `terraform.tfvars`, also update the replacement expression above.

## Step 6 — Verify Cluster Autoscaler and ASG discovery

On the control plane:

```bash
kubectl get deployment cluster-autoscaler -n kube-system
kubectl logs -n kube-system deployment/cluster-autoscaler --tail=200
```

In another shell, inspect the ASG:

```bash
aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names rohit-k8s-lab-workers \
  --region ap-south-1 \
  --query 'AutoScalingGroups[0].[MinSize,DesiredCapacity,MaxSize]' \
  --output table
```

The ASG has these discovery tags:

- `k8s.io/cluster-autoscaler/enabled=true`
- `k8s.io/cluster-autoscaler/rohit-k8s-lab=owned`

The IAM role attached to the control plane allows the Autoscaler to read ASG/EC2 metadata and change capacity only for the worker ASG. Terraform ignores future changes to `desired_capacity`, so a later `terraform apply` will not reset the capacity selected by Cluster Autoscaler.

If you change `project_name`, the ASG name and cluster discovery tags change too. The AWS CLI command above must use the new name.

## Step 7 — Install Metrics Server for HPA

Cluster Autoscaler does not require Metrics Server for CPU-based HPA; HPA does. To practise the HPA-to-Cluster-Autoscaler flow, install Metrics Server:

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

For this learning cluster only, if kubelet serving certificates are not trusted by Metrics Server, you can add the insecure TLS flag:

```bash
kubectl patch deployment metrics-server -n kube-system --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
kubectl rollout status deployment/metrics-server -n kube-system
kubectl top nodes
```

Do not use `--kubelet-insecure-tls` in production. Configure trusted kubelet serving certificates instead.

## Step 8 — Deploy the HPA demo

Apply the included demo manifest:

```bash
kubectl apply -f manifests/php-apache-hpa.yaml
kubectl get deploy,svc,hpa
```

Start one BusyBox load generator:

```bash
kubectl run load-generator \
  --image=busybox:1.36 \
  --restart=Never \
  -- /bin/sh -c 'while true; do wget -q -O- http://php-apache >/dev/null; done'
```

Watch HPA and Nodes in separate terminals:

```bash
kubectl get hpa -w
```

```bash
kubectl get pods -o wide -w
```

```bash
kubectl get nodes -w
```

```bash
kubectl logs -n kube-system deployment/cluster-autoscaler -f
```

To make enough Pods unschedulable for a scale-up, increase traffic by creating more load generators:

```bash
kubectl run load-generator-2 --image=busybox:1.36 --restart=Never -- /bin/sh -c 'while true; do wget -q -O- http://php-apache >/dev/null; done'
kubectl run load-generator-3 --image=busybox:1.36 --restart=Never -- /bin/sh -c 'while true; do wget -q -O- http://php-apache >/dev/null; done'
kubectl run load-generator-4 --image=busybox:1.36 --restart=Never -- /bin/sh -c 'while true; do wget -q -O- http://php-apache >/dev/null; done'
```

Watch for `TriggeredScaleUp` events and a new EC2 instance launching in the ASG. When the new instance finishes user data, it downloads the current short-lived join config and registers as a new Kubernetes Node.

Stop load:

```bash
kubectl delete pod load-generator load-generator-2 load-generator-3 load-generator-4 --ignore-not-found
```

Cluster Autoscaler will only remove a worker if its Pods can safely be moved and its scale-down rules allow it. It respects the ASG minimum size of two. Scale-down is intentionally delayed; do not expect an immediate node termination.

## Step 9 — Troubleshooting

### Pod is Pending but the ASG does not grow

```bash
kubectl describe pod <pending-pod>
kubectl logs -n kube-system deployment/cluster-autoscaler --tail=300
kubectl get events -A --sort-by=.lastTimestamp
```

A Pending Pod only triggers scale-up if it is unschedulable for a reason the Autoscaler can fix. Check CPU/memory requests, node selectors, affinity, taints/tolerations, PVC constraints, max ASG size and AWS quota.

### Worker EC2 exists but is not a Kubernetes Node

Inspect worker bootstrap output:

```bash
sudo tail -n 200 /var/log/k8s-worker-bootstrap.log
sudo journalctl -u kubelet -n 150 --no-pager
```

Check that:

- The worker instance profile can read the single S3 join object.
- The control-plane instance is healthy and port 6443 is reachable inside the security group.
- The S3 join token is less than two hours old. The control plane rotates it every 30 minutes.
- The control-plane user-data finished and `/var/log/kubeadm-join-publisher.log` shows successful S3 uploads.

### Node has `node.cloudprovider.kubernetes.io/uninitialized` taint

```bash
kubectl get ds -n kube-system aws-cloud-controller-manager
kubectl logs -n kube-system -l k8s-app=aws-cloud-controller-manager --tail=200
kubectl describe node <node-name>
```

Check that the AWS CCM version is from the Kubernetes 1.36 line, the nodes are named with EC2 instance IDs, cluster/VPC/subnet/instance tags are present, and the node IAM role allows the required EC2 Describe actions.

### Terraform wants to reset worker ASG capacity

The ASG resource has `lifecycle { ignore_changes = [desired_capacity] }` specifically because Cluster Autoscaler owns that value after initial creation. Do not remove that lifecycle rule.

## Step 10 — Cleanup (important)

This lab creates billable EC2 instances, EBS volumes, an Elastic IP, an S3 bucket and other AWS resources. When finished, remove the Kubernetes demo resources (optional) and destroy the infrastructure from the same Terraform working directory and state:

```powershell
terraform plan -destroy
terraform destroy
```

Confirm the ASG, all its EC2 instances, control-plane EC2, optional Terraform runner, EIP, S3 bucket and VPC are gone in the AWS Console. If you enabled the optional runner, it is also removed by `terraform destroy`.

Do not delete the project folder or `terraform.tfstate` before destroy. The state file is needed by Terraform to identify what it created.

## Important limitations

- One control plane means the cluster has a single point of failure. If it stops, the Kubernetes API, etcd and Cluster Autoscaler stop.
- One AZ is used to keep this lab inexpensive and simple. A production worker group should span multiple AZs or use separate node groups per AZ where storage topology requires it.
- Workers use public IPs to download packages and images. Security group inbound access is still restricted to the cluster SG; SSH/API access is restricted to `admin_cidr`.
- The private S3 object contains a short-lived kubeadm bootstrap token. It is encrypted at rest and accessible only to the control-plane and worker instance roles. This simple mechanism is for learning, not a replacement for a hardened production machine identity/bootstrap service.
- No EBS CSI driver, AWS Load Balancer Controller, ingress controller, or production-grade storage/network policy is installed by this project.
- The optional Terraform runner has an SSM-only EC2 role. Authenticate with AWS SSO on that host; never paste long-lived access keys into cloud-init, user data, Terraform variables or source control.
