# ---------------------------------------------------------------------------
# GitProfile Terraform — AWS Infrastructure
#
# Provisions the same resources as docker-compose.yml but in AWS:
#   - VPC, ECS Fargate, ALB, RDS PostgreSQL, Secrets Manager
#
# This deploys the EXISTING Express API (server/ on port 4174), not a
# second backend.
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# VPC
# ---------------------------------------------------------------------------
resource "aws_vpc" "gitprofile" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "gitprofile-vpc"
    Environment = "production"
  }
}

resource "aws_subnet" "public" {
  count             = var.max_azs
  vpc_id            = aws_vpc.gitprofile.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone = data.aws_availability_zones.available.names[count.index]

  map_public_ip_on_launch = true

  tags = {
    Name        = "gitprofile-public-${count.index}"
    Tier        = "public"
    Environment = "production"
  }
}

resource "aws_subnet" "private" {
  count             = var.max_azs
  vpc_id            = aws_vpc.gitprofile.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, var.max_azs + count.index)
  availability_zone = data.aws_availability_zones.available.names[count.index]

  map_public_ip_on_launch = false

  tags = {
    Name        = "gitprofile-private-${count.index}"
    Tier        = "private"
    Environment = "production"
  }
}

resource "aws_internet_gateway" "gitprofile" {
  vpc_id = aws_vpc.gitprofile.id

  tags = {
    Name        = "gitprofile-igw"
    Environment = "production"
  }
}

resource "aws_nat_gateway" "gitprofile" {
  count          = var.max_azs
  allocation_id  = aws_eat_nat[count.index].id
  subnet_id      = aws_subnet.public[count.index].id
  connectivity_type = "public"

  tags = {
    Name        = "gitprofile-nat-${count.index}"
    Environment = "production"
  }
}

resource "aws_eat_nat" "gitprofile" {
  count = var.max_azs
  domain = "vpc"

  tags = {
    Name        = "gitprofile-nat-eip-${count.index}"
    Environment = "production"
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# ---------------------------------------------------------------------------
# ECR Repository
# ---------------------------------------------------------------------------
resource "aws_ecr_repository" "gitprofile" {
  name                 = "gitprofile"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  lifecycle_policy {
    policy = jsonencode({
      rules = [
        {
          rulePriority = 1
          description  = "Keep last 10 images"
          selection = {
            tagStatus     = "any"
            countType     = "imageCountMoreThan"
            countNumber   = 10
            tagPrefixList = [""]
          }
          action = { type = "expire" }
        }
      ]
    })
  }

  tags = {
    Name        = "gitprofile-ecr"
    Environment = "production"
  }
}

# ---------------------------------------------------------------------------
# ECS Cluster
# ---------------------------------------------------------------------------
resource "aws_ecs_cluster" "gitprofile" {
  name = "gitprofile"
  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = {
    Name        = "gitprofile-cluster"
    Environment = "production"
  }
}

# ---------------------------------------------------------------------------
# Security Groups
# ---------------------------------------------------------------------------
resource "aws_security_group" "alb" {
  name        = "gitprofile-alb-sg"
  description = "Allow HTTP/HTTPS to ALB"
  vpc_id      = aws_vpc.gitprofile.id

  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "gitprofile-alb-sg"
    Environment = "production"
  }
}

resource "aws_security_group" "ecs" {
  name        = "gitprofile-ecs-sg"
  description = "Allow traffic from ALB to ECS tasks"
  vpc_id      = aws_vpc.gitprofile.id

  ingress {
    description = "From ALB"
    from_port   = 4174
    to_port     = 4174
    protocol    = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "gitprofile-ecs-sg"
    Environment = "production"
  }
}

resource "aws_security_group" "rds" {
  name        = "gitprofile-rds-sg"
  description = "Allow PostgreSQL from ECS tasks"
  vpc_id      = aws_vpc.gitprofile.id

  ingress {
    description = "PostgreSQL from ECS"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    security_groups = [aws_security_group.ecs.id]
  }

  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "gitprofile-rds-sg"
    Environment = "production"
  }
}

# ---------------------------------------------------------------------------
# RDS PostgreSQL
# ---------------------------------------------------------------------------
resource "aws_db_subnet_group" "gitprofile" {
  name       = "gitprofile-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = {
    Name        = "gitprofile-db-subnet-group"
    Environment = "production"
  }
}

resource "aws_db_instance" "gitprofile" {
  identifier       = "gitprofile"
  engine           = "postgres"
  engine_version   = "15.7"
  instance_class   = var.db_instance_class
  allocated_storage = var.db_allocated_storage
  max_allocated_storage = 100
  storage_type     = "gp3"
  db_name          = "gitprofile"
  username         = "gitprofile"
  password         = random_password.db_password.result
  port             = 5432
  vpc_security_group_ids = [aws_security_group.rds.id]
  db_subnet_group_name   = aws_db_subnet_group.gitprofile.name
  backup_retention_period = 7
  skip_final_snapshot     = true
  deletion_protection     = false
  multi_az                = false
  storage_encrypted       = true

  tags = {
    Name        = "gitprofile-db"
    Environment = "production"
  }
}

resource "random_password" "db_password" {
  length  = 16
  special = true
  upper   = true
  lower   = true
  numeric = true
}

# ---------------------------------------------------------------------------
# Secrets Manager
# ---------------------------------------------------------------------------
resource "aws_secretsmanager_secret" "github_token" {
  name        = "gitprofile/github-token"
  description = "GitHub PAT for gitprofile API"
}

resource "aws_secretsmanager_secret_version" "github_token" {
  secret_id     = aws_secretsmanager_secret.github_token.id
  secret_string = var.github_token
}

resource "aws_secretsmanager_secret" "openclaw_token" {
  name        = "gitprofile/openclaw-gateway-token"
  description = "OpenClaw gateway token"
}

resource "aws_secretsmanager_secret_version" "openclaw_token" {
  secret_id     = aws_secretsmanager_secret.openclaw_token.id
  secret_string = var.openclaw_gateway_token
}

# ---------------------------------------------------------------------------
# CloudWatch Log Group
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "gitprofile" {
  name              = "/ecs/gitprofile"
  retention_in_days = 7

  tags = {
    Name        = "gitprofile-log-group"
    Environment = "production"
  }
}

# ---------------------------------------------------------------------------
# ECS Task Execution Role
# ---------------------------------------------------------------------------
resource "aws_iam_role" "ecs_task_execution" {
  name               = "gitprofile-ecs-task-execution-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "ecs-tasks.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "ecs_secrets" {
  name = "gitprofile-ecs-secrets"
  role = aws_iam_role.ecs_task_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = [
          aws_secretsmanager_secret.github_token.arn,
          aws_secretsmanager_secret.openclaw_token.arn,
        ]
      }
    ]
  })
}

# ---------------------------------------------------------------------------
# ECS Task Definition
# ---------------------------------------------------------------------------
resource "aws_ecs_task_definition" "gitprofile" {
  family                   = "gitprofile"
  cpu                      = var.fargate_cpu
  memory                   = var.fargate_memory
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  execution_role_arn       = aws_iam_role.ecs_task_execution.arn
  task_role_arn            = aws_iam_role.ecs_task_execution.arn
  runtime_platform {
    cpu_architecture = "X86_64"
    operating_system_family = "LINUX"
  }
  container_definitions = jsonencode([
    {
      name      = "gitprofile-api"
      image     = "${aws_ecr_repository.gitprofile.repository_url}:latest"
      portMappings = [
        {
          containerPort = 4174
          hostPort      = 4174
          protocol      = "tcp"
        }
      ]
      essential = true
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.gitprofile.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "gitprofile"
        }
      }
      environment = [
        { name = "NODE_ENV", value = "production" },
        { name = "API_HOST", value = "0.0.0.0" },
        { name = "API_PORT", value = "4174" },
        { name = "REDDIT_SUBREDDIT", value = var.reddit_subreddit },
        { name = "VLLM_API_URL", value = "http://vllm:8000/v1/chat/completions" },
        { name = "VLLM_MODEL", value = var.vllm_model }
      ]
      secrets = [
        { name = "GITHUB_TOKEN", valueFrom = aws_secretsmanager_secret.github_token.arn },
        { name = "VLLM_API_KEY", valueFrom = aws_secretsmanager_secret.openclaw_token.arn }
      ]
      healthCheck = {
        command     = ["CMD-SHELL", "curl -f http://localhost:4174/healthz || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 5
      }
    }
  ])
  tags = {
    Name        = "gitprofile-task-def"
    Environment = "production"
  }
}

# ---------------------------------------------------------------------------
# Application Load Balancer
# ---------------------------------------------------------------------------
resource "aws_lb" "gitprofile" {
  name               = "gitprofile-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = aws_subnet.public[*].id
  enable_deletion_protection = false

  tags = {
    Name        = "gitprofile-alb"
    Environment = "production"
  }
}

resource "aws_lb_target_group" "gitprofile" {
  name     = "gitprofile-tg"
  port     = 4174
  protocol = "HTTP"
  vpc_id   = aws_vpc.gitprofile.id

  health_check {
    path     = "/healthz"
    port     = "4174"
    protocol = "HTTP"
    interval = 30
    timeout  = 5
    healthy_threshold = 3
    unhealthy_threshold = 3
  }

  tags = {
    Name        = "gitprofile-tg"
    Environment = "production"
  }
}

resource "aws_lb_listener" "gitprofile_http" {
  load_balancer_arn = aws_lb.gitprofile.id
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.gitprofile.arn
  }
}

# ---------------------------------------------------------------------------
# ECS Service
# ---------------------------------------------------------------------------
resource "aws_ecs_service" "gitprofile" {
  name            = "gitprofile-service"
  cluster         = aws_ecs_cluster.gitprofile.id
  task_definition = aws_ecs_task_definition.gitprofile.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets         = aws_subnet.private[*].id
    security_groups = [aws_security_group.ecs.id]
    assign_public_ip = false
  }

  load_balancers {
    target_group_arn = aws_lb_target_group.gitprofile.arn
    container_name   = "gitprofile-api"
    container_port   = 4174
  }

  depends_on = [
    aws_lb_listener.gitprofile_http,
  ]

  tags = {
    Name        = "gitprofile-service"
    Environment = "production"
  }
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------
output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.gitprofile.dns_name
}

output "ecr_repository_url" {
  description = "ECR repository URL"
  value       = aws_ecr_repository.gitprofile.repository_url
}

output "cluster_name" {
  description = "ECS cluster name"
  value       = aws_ecs_cluster.gitprofile.name
}

output "db_endpoint" {
  description = "RDS PostgreSQL endpoint"
  value       = aws_db_instance.gitprofile.endpoint
  sensitive   = true
}
