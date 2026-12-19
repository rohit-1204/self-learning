variable "aws_region" {
  default = "ap-south-1"
}

variable "key_name" {
  description = "Existing EC2 key pair"
  type        = string
}

variable "my_ip" {
  description = "Your public IP address with /32"
  type        = string
}

variable "instance_type" {
  default = "t3.medium"
}