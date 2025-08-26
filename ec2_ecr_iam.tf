resource "aws_ecr_repository" "api" {
  name = "${var.project_name}-api"
  image_scanning_configuration { scan_on_push = true }
  tags = { Name = "${var.project_name}-ecr" }
}

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2_role" {
  name               = "${var.project_name}-ec2-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "ec2_ssm" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_policy" "ssm_read" {
  name = "${var.project_name}-ssm-read"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Effect   = "Allow",
      Action   = ["ssm:GetParameter", "ssm:GetParameters"],
      Resource = ["arn:aws:ssm:${var.region}:*:parameter/${var.project_name}/db/*"]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ec2_ssm_read_attach" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.ssm_read.arn
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project_name}-ec2-profile"
  role = aws_iam_role.ec2_role.name
}

resource "aws_security_group" "ec2_sg" {
  name   = "${var.project_name}-ec2-sg"
  vpc_id = aws_vpc.main.id

  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.project_name}-ec2-sg" }
}

locals {
  ecr_uri   = "${aws_ecr_repository.api.repository_url}:latest"
  user_data = <<-EOT
    #!/bin/bash
    set -eux
    apt-get update -y
    apt-get install -y docker.io awscli jq
    systemctl enable docker --now

    $(aws ecr get-login-password --region ${var.region} | docker login --username AWS --password-stdin ${aws_ecr_repository.api.repository_url})

    DB_HOST=$(aws ssm get-parameter --name "/${var.project_name}/db/host" --with-decryption --query Parameter.Value --output text || echo "")
    DB_PORT=$(aws ssm get-parameter --name "/${var.project_name}/db/port" --query Parameter.Value --output text || echo "5432")
    DB_NAME=$(aws ssm get-parameter --name "/${var.project_name}/db/name" --query Parameter.Value --output text || echo "appdb")
    DB_USER=$(aws ssm get-parameter --name "/${var.project_name}/db/user" --with-decryption --query Parameter.Value --output text || echo "appuser")
    DB_PASSWORD=$(aws ssm get-parameter --name "/${var.project_name}/db/password" --with-decryption --query Parameter.Value --output text || echo "")

    docker pull ${local.ecr_uri}
    docker run -d --restart=always -p 8080:8080 \
      -e DB_HOST=$DB_HOST -e DB_PORT=$DB_PORT -e DB_NAME=$DB_NAME \
      -e DB_USER=$DB_USER -e DB_PASSWORD=$DB_PASSWORD \
      --name api ${local.ecr_uri}
  EOT
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

resource "aws_instance" "app" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = element(values(aws_subnet.public)[*].id, 0)
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.ec2_profile.name
  vpc_security_group_ids      = [aws_security_group.ec2_sg.id]
  user_data                   = base64encode(local.user_data)
  tags                        = { Name = "${var.project_name}-ec2" }
}

resource "aws_lb_target_group_attachment" "ec2_attach" {
  target_group_arn = aws_lb_target_group.app_tg.arn
  target_id        = aws_instance.app.id
  port             = 8080
}
