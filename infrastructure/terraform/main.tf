provider "aws" {
  region = "ap-southeast-1"
}

variable "ssh_ip" {
  description = "Public IPv4 address allowed to access SSH"
  type        = string

  validation {
    condition     = can(cidrnetmask("${var.ssh_ip}/32"))
    error_message = "Enter a valid IPv4 address."
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  owners = ["099720109477"]
}

data "aws_subnet" "default" {
  availability_zone = "ap-southeast-1a"
  default_for_az    = true
}

resource "aws_instance" "app_server" {
  count         = 1
  ami           = data.aws_ami.ubuntu.id
  instance_type = "m7i-flex.large"
  key_name      = "devops"

  subnet_id                   = data.aws_subnet.default.id
  associate_public_ip_address = true
  iam_instance_profile        = "capstone-ec2-ssm-role"

  vpc_security_group_ids = [
    aws_security_group.sg_web.id
  ]

  root_block_device {
    volume_size           = 50
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "capstone-ec2-${count.index + 1}"
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [ami]
  }
}

resource "aws_security_group" "sg_web" {
  name   = "capstone-ec2-sg-web"
  vpc_id = data.aws_subnet.default.vpc_id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["${var.ssh_ip}/32"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

output "public_ip" {
  value = aws_instance.app_server[*].public_ip
}