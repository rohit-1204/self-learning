aws_region = "ap-south-1"
project_name = "rohit-k8s-lab"

# Replace this with your current public IPv4 address /32.
admin_cidr = "223.228.32.166/32"

# Create this key pair in EC2 > Key Pairs before running Terraform.
ec2_key_name = "Linux Server Key"

control_plane_instance_type = "t3.medium"
worker_instance_type = "t3.medium"
worker_min_size = 2
worker_desired_capacity = 2
worker_max_size = 4

# Optional Linux EC2 with Terraform + AWS CLI installed.
# It has SSM access only; use AWS SSO on it for AWS credentials.
create_terraform_runner = true
terraform_runner_instance_type = "t3.small"
