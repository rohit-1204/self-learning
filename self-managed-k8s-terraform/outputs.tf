output "cluster_name" {
  value       = var.project_name
  description = "Kubernetes cluster name used in AWS tags and Cluster Autoscaler discovery."
}

output "aws_region" {
  value = var.aws_region
}

output "control_plane_public_ip" {
  value       = aws_eip.control_plane.public_ip
  description = "Elastic IP for SSH and external Kubernetes API access."
}

output "control_plane_private_ip" {
  value       = aws_instance.control_plane.private_ip
  description = "Private IP used by worker nodes to join the control plane."
}

output "control_plane_ssh_command" {
  value       = "ssh -i <your-key.pem> ubuntu@${aws_eip.control_plane.public_ip}"
  description = "SSH command for the control plane."
}

output "worker_auto_scaling_group" {
  value       = aws_autoscaling_group.workers.name
  description = "Worker Auto Scaling Group managed by Cluster Autoscaler."
}

output "worker_asg_min_max" {
  value = {
    min = aws_autoscaling_group.workers.min_size
    max = aws_autoscaling_group.workers.max_size
  }
}

output "join_config_bucket" {
  value       = aws_s3_bucket.join_config.bucket
  description = "Private S3 bucket used for short-lived kubeadm join bootstrap data."
}

output "terraform_runner_public_ip" {
  value       = var.create_terraform_runner ? aws_instance.terraform_runner[0].public_ip : null
  description = "Public IP of the optional Terraform runner EC2."
}

output "api_server_public_endpoint" {
  value       = "https://${aws_eip.control_plane.public_ip}:6443"
  description = "Public API endpoint; access is restricted to admin_cidr in the security group."
}
