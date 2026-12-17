data "aws_caller_identity" "current" {}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "random_id" "join_bucket_suffix" {
  byte_length = 4
}

locals {
  cluster_tag_key = "kubernetes.io/cluster/${var.project_name}"
  worker_asg_name = "${var.project_name}-workers"
  join_object_key = "bootstrap/kubeadm-join.yaml"

  common_instance_tags = {
    (local.cluster_tag_key) = "owned"
    KubernetesCluster       = var.project_name
  }

  control_plane_user_data = replace(
    replace(
      replace(
        replace(
          replace(file("${path.module}/scripts/control-plane-bootstrap.sh"), "__AWS_REGION__", var.aws_region),
          "__JOIN_BUCKET__", aws_s3_bucket.join_config.bucket
        ),
        "__JOIN_OBJECT_KEY__", local.join_object_key
      ),
      "__CLUSTER_NAME__", var.project_name
    ),
    "__CONTROL_PLANE_PRIVATE_IP__", var.control_plane_private_ip
  )

  control_plane_user_data_final = replace(
    replace(
      replace(
        replace(
          replace(local.control_plane_user_data, "__CONTROL_PLANE_PUBLIC_IP__", aws_eip.control_plane.public_ip),
          "__KUBERNETES_VERSION__", var.kubernetes_version
        ),
        "__CA_VERSION__", var.cluster_autoscaler_version
      ),
      "__CCM_VERSION__", var.aws_cloud_provider_version
    ),
    "__FLANNEL_VERSION__", var.flannel_version
  )

  worker_user_data = replace(
    replace(
      replace(
        replace(file("${path.module}/scripts/worker-bootstrap.sh"), "__AWS_REGION__", var.aws_region),
        "__JOIN_BUCKET__", aws_s3_bucket.join_config.bucket
      ),
      "__JOIN_OBJECT_KEY__", local.join_object_key
    ),
    "__KUBERNETES_VERSION__", var.kubernetes_version
  )
}

# -----------------------------
# Network: single-AZ learning VPC
# -----------------------------
resource "aws_vpc" "lab" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name                    = "${var.project_name}-vpc"
    (local.cluster_tag_key) = "owned"
  }
}

resource "aws_internet_gateway" "lab" {
  vpc_id = aws_vpc.lab.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name                    = "${var.project_name}-public-subnet"
    (local.cluster_tag_key) = "owned"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.lab.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.lab.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "kubernetes" {
  name        = "${var.project_name}-sg"
  description = "Self-managed Kubernetes lab. Cluster traffic is allowed only between members of this security group."
  vpc_id      = aws_vpc.lab.id

  ingress {
    description = "SSH from the administrator public IP only"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description = "Kubernetes API from the administrator public IP only"
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description = "All node-to-node and control-plane-to-node traffic inside this security group"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }

  egress {
    description = "Outbound access for package downloads, image pulls, AWS APIs and cluster traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name                    = "${var.project_name}-sg"
    (local.cluster_tag_key) = "owned"
  }
}

# -----------------------------
# Private, encrypted bootstrap handoff
# The control plane publishes a short-lived kubeadm join token.
# Worker instances can only read this single object.
# -----------------------------
resource "aws_s3_bucket" "join_config" {
  bucket        = "${var.project_name}-join-${random_id.join_bucket_suffix.hex}"
  force_destroy = true

  tags = {
    Name = "${var.project_name}-join-config"
  }
}

resource "aws_s3_bucket_public_access_block" "join_config" {
  bucket                  = aws_s3_bucket.join_config.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "join_config" {
  bucket = aws_s3_bucket.join_config.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_policy" "join_config" {
  bucket = aws_s3_bucket.join_config.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource = [
        aws_s3_bucket.join_config.arn,
        "${aws_s3_bucket.join_config.arn}/*"
      ]
      Condition = {
        Bool = { "aws:SecureTransport" = "false" }
      }
    }]
  })
}

# -----------------------------
# IAM: EC2 instance roles
# -----------------------------
data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "control_plane" {
  name               = "${var.project_name}-control-plane-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy" "control_plane" {
  name = "${var.project_name}-control-plane-policy"
  role = aws_iam_role.control_plane.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "CloudControllerAndAutoscalerRead"
        Effect   = "Allow"
        Action   = concat(["ec2:Describe*", "ec2:GetInstanceTypesFromInstanceRequirements"], [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeScalingActivities",
          "autoscaling:DescribeTags"
        ])
        Resource = "*"
      },
      {
        Sid      = "ClusterAutoscalerScaleOnlyThisWorkerGroup"
        Effect   = "Allow"
        Action   = [
          "autoscaling:SetDesiredCapacity",
          "autoscaling:TerminateInstanceInAutoScalingGroup"
        ]
        Resource = "arn:aws:autoscaling:${var.aws_region}:${data.aws_caller_identity.current.account_id}:autoScalingGroup:*:autoScalingGroupName/${local.worker_asg_name}"
      },
      {
        Sid      = "PublishShortLivedJoinConfiguration"
        Effect   = "Allow"
        Action   = ["s3:PutObject"]
        Resource = "${aws_s3_bucket.join_config.arn}/${local.join_object_key}"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "control_plane" {
  name = "${var.project_name}-control-plane-profile"
  role = aws_iam_role.control_plane.name
}

resource "aws_iam_role" "worker" {
  name               = "${var.project_name}-worker-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy" "worker" {
  name = "${var.project_name}-worker-policy"
  role = aws_iam_role.worker.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AWSCloudProviderNodeRead"
        Effect   = "Allow"
        Action   = ["ec2:DescribeInstances", "ec2:DescribeRegions"]
        Resource = "*"
      },
      {
        Sid      = "ReadOnlyTheJoinBootstrapObject"
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = "${aws_s3_bucket.join_config.arn}/${local.join_object_key}"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "worker_ssm" {
  role       = aws_iam_role.worker.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "worker" {
  name = "${var.project_name}-worker-profile"
  role = aws_iam_role.worker.name
}

# -----------------------------
# Control plane EC2
# -----------------------------
resource "aws_eip" "control_plane" {
  domain = "vpc"

  depends_on = [aws_internet_gateway.lab]

  tags = {
    Name = "${var.project_name}-control-plane-eip"
  }
}

resource "aws_instance" "control_plane" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.control_plane_instance_type
  subnet_id                   = aws_subnet.public.id
  private_ip                  = var.control_plane_private_ip
  vpc_security_group_ids      = [aws_security_group.kubernetes.id]
  associate_public_ip_address = true
  key_name                    = var.ec2_key_name
  iam_instance_profile        = aws_iam_instance_profile.control_plane.name
  user_data                   = local.control_plane_user_data_final
  user_data_replace_on_change = true

  root_block_device {
    volume_size           = 30
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  tags = merge(local.common_instance_tags, {
    Name = "${var.project_name}-control-plane"
  })

  depends_on = [
    aws_iam_role_policy.control_plane,
    aws_s3_bucket_policy.join_config,
    aws_route_table_association.public
  ]
}

resource "aws_eip_association" "control_plane" {
  instance_id   = aws_instance.control_plane.id
  allocation_id = aws_eip.control_plane.id
}

# -----------------------------
# Worker launch template and Auto Scaling Group
# -----------------------------
resource "aws_launch_template" "workers" {
  name_prefix   = "${var.project_name}-worker-"
  image_id      = data.aws_ami.ubuntu.id
  instance_type = var.worker_instance_type
  user_data     = base64encode(local.worker_user_data)

  iam_instance_profile {
    name = aws_iam_instance_profile.worker.name
  }

  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [aws_security_group.kubernetes.id]
    delete_on_termination       = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  block_device_mappings {
    device_name = "/dev/sda1"

    ebs {
      volume_size           = 30
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  tag_specifications {
    resource_type = "instance"
    tags = merge(local.common_instance_tags, {
      Name = "${var.project_name}-worker"
    })
  }

  tag_specifications {
    resource_type = "volume"
    tags = {
      Name = "${var.project_name}-worker-volume"
    }
  }

  depends_on = [
    aws_iam_role_policy.worker,
    aws_iam_role_policy_attachment.worker_ssm
  ]
}

resource "aws_autoscaling_group" "workers" {
  name                      = local.worker_asg_name
  force_delete              = true
  min_size                  = var.worker_min_size
  desired_capacity          = var.worker_desired_capacity
  max_size                  = var.worker_max_size
  vpc_zone_identifier       = [aws_subnet.public.id]
  health_check_type         = "EC2"
  health_check_grace_period = 900
  default_cooldown          = 120
  wait_for_capacity_timeout = "20m"

  launch_template {
    id      = aws_launch_template.workers.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-worker"
    propagate_at_launch = false
  }

  tag {
    key                 = local.cluster_tag_key
    value               = "owned"
    propagate_at_launch = false
  }

  tag {
    key                 = "k8s.io/cluster-autoscaler/enabled"
    value               = "true"
    propagate_at_launch = false
  }

  tag {
    key                 = "k8s.io/cluster-autoscaler/${var.project_name}"
    value               = "owned"
    propagate_at_launch = false
  }

  tag {
    key                 = "KubernetesCluster"
    value               = var.project_name
    propagate_at_launch = false
  }

  lifecycle {
    # Cluster Autoscaler changes desired_capacity. Terraform must not reset it on every apply.
    ignore_changes = [desired_capacity]
  }

  depends_on = [
    aws_route_table_association.public,
    aws_iam_role_policy.worker,
    aws_instance.control_plane
  ]
}

# -----------------------------
# Optional Linux Terraform workstation
# SSM role has no infrastructure-provisioning permissions. Use AWS SSO from the machine.
# -----------------------------
resource "aws_iam_role" "terraform_runner" {
  count              = var.create_terraform_runner ? 1 : 0
  name               = "${var.project_name}-terraform-runner-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy_attachment" "terraform_runner_ssm" {
  count      = var.create_terraform_runner ? 1 : 0
  role       = aws_iam_role.terraform_runner[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "terraform_runner" {
  count = var.create_terraform_runner ? 1 : 0
  name  = "${var.project_name}-terraform-runner-profile"
  role  = aws_iam_role.terraform_runner[0].name
}

resource "aws_instance" "terraform_runner" {
  count                       = var.create_terraform_runner ? 1 : 0
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.terraform_runner_instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.kubernetes.id]
  associate_public_ip_address = true
  key_name                    = var.ec2_key_name
  iam_instance_profile        = aws_iam_instance_profile.terraform_runner[0].name
  user_data                   = file("${path.module}/scripts/terraform-runner-bootstrap.sh")
  user_data_replace_on_change = true

  root_block_device {
    volume_size           = 20
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  tags = {
    Name = "${var.project_name}-terraform-runner"
  }

  depends_on = [
    aws_iam_role_policy_attachment.terraform_runner_ssm,
    aws_route_table_association.public
  ]
}
