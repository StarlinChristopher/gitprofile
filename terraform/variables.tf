variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "max_azs" {
  description = "Number of Availability Zones"
  type        = number
  default     = 3
}

variable "fargate_cpu" {
  description = "ECS Fargate CPU units"
  type        = number
  default     = 1024
}

variable "fargate_memory" {
  description = "ECS Fargate memory in MiB"
  type        = number
  default     = 2048
}

variable "desired_count" {
  description = "Number of Fargate tasks"
  type        = number
  default     = 1
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.micro"
}

variable "db_allocated_storage" {
  description = "RDS allocated storage in GB"
  type        = number
  default     = 20
}

variable "domain_name" {
  description = "Custom domain name (optional)"
  type        = string
  default     = null
}

variable "certificate_arn" {
  description = "ACM certificate ARN for HTTPS (optional)"
  type        = string
  default     = null
}

variable "github_token" {
  description = "GitHub PAT for gitprofile API"
  type        = string
  default     = ""
  sensitive   = true
}

variable "openclaw_gateway_token" {
  description = "OpenClaw gateway token"
  type        = string
  default     = ""
  sensitive   = true
}

variable "reddit_subreddit" {
  description = "Reddit subreddit for gallery"
  type        = string
  default     = "wallpaper"
}

variable "vllm_model" {
  description = "vLLM model name"
  type        = string
  default     = "Qwen/Qwen2.5-1.5B-Instruct"
}
