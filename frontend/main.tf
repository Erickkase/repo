########################################
# PROVIDER
########################################
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      project = "hola-mundo-aws-2025-frontend"
      stack   = "frontend"
    }
  }
}

########################################
# VPC (MÓDULO)
########################################

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "2.77.0"

  name = "main-vpc-frontend"
  cidr = "10.0.0.0/16"

  azs            = ["us-east-1a", "us-east-1b"]
  public_subnets = ["10.0.4.0/24", "10.0.5.0/24"]

  enable_dns_hostnames = true
  enable_dns_support   = true
}

########################################
# SECURITY GROUPS
########################################

# SG del Load Balancer: permite HTTP desde Internet
resource "aws_security_group" "frontend_lb" {
  name        = "frontend-lb-sg"
  description = "Allow HTTP from internet to ALB"
  vpc_id      = module.vpc.vpc_id

  ingress {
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

# SG de las instancias: solo permite tráfico desde el ALB
resource "aws_security_group" "frontend_instance" {
  name        = "frontend-instance-sg"
  description = "Allow HTTP from ALB only"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.frontend_lb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

########################################
# LAUNCH CONFIGURATION (PLANTILLA EC2)
########################################

resource "aws_launch_configuration" "frontend" {
  name_prefix = "frontend-asg-"

  # Amazon Linux 2 en us-east-1
  image_id      = "ami-0cff7528ff583bf9a"
  instance_type = "t3.micro"

  # Script que instala Docker y levanta el contenedor del front
  user_data = file("${path.module}/user-data.sh")

  security_groups = [aws_security_group.frontend_instance.id]

  lifecycle {
    create_before_destroy = true
  }
}

########################################
# AUTO SCALING GROUP (2–3 INSTANCIAS)
########################################

resource "aws_autoscaling_group" "frontend" {
  name                 = "frontend-asg"
  min_size             = 2
  max_size             = 3
  desired_capacity     = 2
  launch_configuration = aws_launch_configuration.frontend.name
  vpc_zone_identifier  = module.vpc.public_subnets

  health_check_type         = "ELB"
  health_check_grace_period = 120

  tag {
    key                 = "Name"
    value               = "frontend-ec2"
    propagate_at_launch = true
  }

  lifecycle {
    ignore_changes = [desired_capacity, target_group_arns]
  }
}

########################################
# LOAD BALANCER + TARGET GROUP
########################################

resource "aws_lb" "frontend" {
  name               = "frontend-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.frontend_lb.id]
  subnets            = module.vpc.public_subnets
}

resource "aws_lb_target_group" "frontend" {
  name     = "frontend-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = module.vpc.vpc_id

  health_check {
    path                = "/"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    matcher             = "200"
  }
}

resource "aws_lb_listener" "frontend" {
  load_balancer_arn = aws_lb.frontend.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend.arn
  }
}

# Conectar ASG → Target Group del ALB
resource "aws_autoscaling_attachment" "frontend" {
  autoscaling_group_name = aws_autoscaling_group.frontend.id
  lb_target_group_arn    = aws_lb_target_group.frontend.arn
}

########################################
# POLÍTICAS DE AUTOSCALADO (3 REGLAS)
########################################

# 1) SCALE OUT por CPU ALTA
resource "aws_autoscaling_policy" "frontend_scale_out_cpu" {
  name                   = "frontend-scale-out-cpu"
  autoscaling_group_name = aws_autoscaling_group.frontend.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = 1        # +1 instancia
  cooldown               = 120
}

resource "aws_cloudwatch_metric_alarm" "frontend_cpu_high" {
  alarm_name          = "frontend-cpu-high"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Average"
  threshold           = 70

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.frontend.name
  }

  alarm_actions = [aws_autoscaling_policy.frontend_scale_out_cpu.arn]
}

# 2) SCALE IN por CPU BAJA
resource "aws_autoscaling_policy" "frontend_scale_in_cpu" {
  name                   = "frontend-scale-in-cpu"
  autoscaling_group_name = aws_autoscaling_group.frontend.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = -1       # -1 instancia
  cooldown               = 300
}

resource "aws_cloudwatch_metric_alarm" "frontend_cpu_low" {
  alarm_name          = "frontend-cpu-low"
  comparison_operator = "LessThanOrEqualToThreshold"
  evaluation_periods  = 3
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Average"
  threshold           = 20

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.frontend.name
  }

  alarm_actions = [aws_autoscaling_policy.frontend_scale_in_cpu.arn]
}

# 3) SCALE OUT por NETWORK IN ALTA
resource "aws_autoscaling_policy" "frontend_scale_out_network_in" {
  name                   = "frontend-scale-out-network-in"
  autoscaling_group_name = aws_autoscaling_group.frontend.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = 1
  cooldown               = 180
}

resource "aws_cloudwatch_metric_alarm" "frontend_network_in_high" {
  alarm_name          = "frontend-network-in-high"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 2
  metric_name         = "NetworkIn"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Average"

  # Umbral de ejemplo: 5 MB/minuto
  threshold = 5000000

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.frontend.name
  }

  alarm_actions = [aws_autoscaling_policy.frontend_scale_out_network_in.arn]
}
