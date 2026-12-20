terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}

variable "my_ip" {
  description = "Your public IP in CIDR form, for SSH access"
  type        = string
}

# Finds the latest Ubuntu 24.04 image automatically
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# Firewall rules
resource "aws_security_group" "app" {
  name        = "devops-app-sg"
  description = "SSH from my IP, HTTP from anywhere"

  ingress {
    description = "SSH from my IP only"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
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

# The server
resource "aws_instance" "app" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.micro"
  key_name               = "aws-learning-key"
  vpc_security_group_ids = [aws_security_group.app.id]

  user_data = <<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y docker.io git
    systemctl enable --now docker
    git clone https://github.com/Yerragiddi/aws-devops-pipeline.git /opt/app
    cd /opt/app/app
    docker build -t cloud-app .
    docker run -d --restart unless-stopped -p 80:5000 --name myapp cloud-app
  EOF

  user_data_replace_on_change = true

  tags = {
    Name = "devops-portfolio-app"
  }
}

output "public_ip" {
  value = aws_instance.app.public_ip
}
