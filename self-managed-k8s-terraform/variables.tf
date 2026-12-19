variable "aws_region" {
  description = "AWS region for the lab."
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Short project identifier used in resource names."
  type        = string
  default     = "rohit-k8s-lab"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,24}$", var.project_name))
    error_message = "project_name must be 3-24 characters and contain only lowercase letters, numbers, or hyphens."
  }
}

variable "admin_cidr" {
  description = "Your public IP in CIDR notation, for example 203.0.113.10/32. Used for SSH and Kubernetes API access."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0))
    error_message = "Set admin_cidr to a valid CIDR, preferably your current public IP followed by /32."
  }
}

variable "ec2_key_name" {
  description = "Name of an existing EC2 key pair used to SSH to the control-plane instance."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the lab VPC."
  type        = string
  default     = "10.40.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the single public subnet used in this single-AZ lab."
  type        = string
  default     = "10.40.1.0/24"
}

variable "control_plane_private_ip" {
  description = "Static private IP for the single control-plane node. Must be inside public_subnet_cidr."
  type        = string
  default     = "10.40.1.10"
}

variable "control_plane_instance_type" {
  description = "EC2 type for the Kubernetes control plane."
  type        = string
  default     = "t3.medium"
}

variable "worker_instance_type" {
  description = "EC2 type for each Kubernetes worker."
  type        = string
  default     = "t3.medium"
}

variable "worker_min_size" {
  description = "Minimum number of workers in the Auto Scaling Group."
  type        = number
  default     = 2

  validation {
    condition     = var.worker_min_size >= 1
    error_message = "worker_min_size must be at least 1."
  }
}

variable "worker_desired_capacity" {
  description = "Initial worker count. Cluster Autoscaler will change desired capacity after creation."
  type        = number
  default     = 2
}

variable "worker_max_size" {
  description = "Maximum number of workers in the Auto Scaling Group."
  type        = number
  default     = 4

  validation {
    condition     = var.worker_max_size >= var.worker_min_size && var.worker_max_size >= var.worker_desired_capacity
    error_message = "worker_max_size must be greater than or equal to the minimum and desired worker counts."
  }
}

variable "create_terraform_runner" {
  description = "Create an optional small EC2 Linux machine with Terraform and AWS CLI installed. It uses SSM; AWS SSO credentials must be configured by the user."
  type        = bool
  default     = false
}

variable "terraform_runner_instance_type" {
  description = "Instance type for the optional Terraform runner."
  type        = string
  default     = "t3.small"
}

variable "kubernetes_version" {
  description = "Kubernetes patch version. Keep the Cluster Autoscaler and AWS cloud-provider minor versions aligned."
  type        = string
  default     = "1.36.8"
}

variable "cluster_autoscaler_version" {
  description = "Cluster Autoscaler image version compatible with Kubernetes 1.36."
  type        = string
  default     = "1.36.2"
}

variable "aws_cloud_provider_version" {
  description = "AWS Cloud Controller Manager release compatible with Kubernetes 1.36."
  type        = string
  default     = "1.36.1"
}

variable "flannel_version" {
  description = "Flannel release used as the CNI."
  type        = string
  default     = "0.28.11"
}
