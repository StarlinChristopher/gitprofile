#!/usr/bin/env python3
"""GitProfile CDK Stack — AWS.

Provisions:
  - VPC with public/private subnets
  - ECS cluster (Fargate)
  - ECR repository for the Docker image
  - Application Load Balancer (port 80 -> 4174)
  - Fargate service running the existing Express API (api-runtime target)
  - RDS PostgreSQL (matches docker-compose 'postgres' profile)
  - Secrets Manager for GITHUB_TOKEN and OPENCLAW_GATEWAY_TOKEN
  - CloudWatch log group
"""

import aws_cdk as cdk
from aws_cdk import (
    Stack,
    aws_ec2 as ec2,
    aws_ecs as ecs,
    aws_ecr as ecr,
    aws_ecr_assets as ecr_assets,
    aws_ecs_patterns as ecs_patterns,
    aws_rds as rds,
    aws_secretsmanager as secretsmanager,
    aws_iam as iam,
    aws_logs as logs,
    aws_certificatemanager as acm,
    aws_route53 as route53,
    Duration,
    RemovalPolicy,
    CfnOutput,
)
from constructs import Construct


class GitProfileStack(Stack):
    def __init__(self, scope: Construct, construct_id: str, **kwargs) -> None:
        super().__init__(scope, construct_id, **kwargs)

        # ------------------------------------------------------------------
        # Context / parameters
        # ------------------------------------------------------------------
        repo_root = self.node.try_get_context("repo_root") or "../../.."
        domain_name = self.node.try_get_context("domain_name") or None
        certificate_arn = self.node.try_get_context("certificate_arn") or None

        # ------------------------------------------------------------------
        # VPC
        # ------------------------------------------------------------------
        vpc = ec2.Vpc(
            self,
            "GitProfileVpc",
            max_azs=3,
            cidr="10.0.0.0/16",
            nat_gateways=1,
            subnet_configuration=[
                ec2.SubnetConfiguration(
                    name="Public", subnet_type=ec2.SubnetType.PUBLIC, cidr_mask=24
                ),
                ec2.SubnetConfiguration(
                    name="Private", subnet_type=ec2.SubnetType.PRIVATE_WITH_EGRESS, cidr_mask=24
                ),
            ],
        )

        # ------------------------------------------------------------------
        # ECS Cluster
        # ------------------------------------------------------------------
        cluster = ecs.Cluster(self, "GitProfileCluster", vpc=vpc, cluster_name="gitprofile")

        # ------------------------------------------------------------------
        # ECR Repository (for the Docker image built from api-runtime target)
        # ------------------------------------------------------------------
        repository = ecr.Repository(
            self,
            "GitProfileRepository",
            repository_name="gitprofile",
            removal_policy=RemovalPolicy.DESTROY,
            empty_on_delete=True,
        )

        # ------------------------------------------------------------------
        # Secrets Manager
        # ------------------------------------------------------------------
        github_token_secret = secretsmanager.Secret(
            self,
            "GitHubTokenSecret",
            secret_name="gitprofile/github-token",
            description="GitHub PAT for gitprofile API",
            generate_secret_string=secretsmanager.SecretStringGenerator(
                secret_string_template='{"token": ""}',
                generate_string_key="token",
                exclude_characters='@"//\\',
            ),
        )

        openclaw_token_secret = secretsmanager.Secret(
            self,
            "OpenClawTokenSecret",
            secret_name="gitprofile/openclaw-gateway-token",
            description="OpenClaw gateway token",
            generate_secret_string=secretsmanager.SecretStringGenerator(
                secret_string_template='{"token": ""}',
                generate_string_key="token",
                exclude_characters='@"//\\',
            ),
        )

        # ------------------------------------------------------------------
        # CloudWatch Log Group
        # ------------------------------------------------------------------
        log_group = logs.LogGroup(
            self,
            "GitProfileLogGroup",
            log_group_name="/ecs/gitprofile",
            retention=logs.RetentionDays.ONE_WEEK,
            removal_policy=RemovalPolicy.DESTROY,
        )

        # ------------------------------------------------------------------
        # RDS PostgreSQL (matches docker-compose 'postgres' profile)
        # ------------------------------------------------------------------
        db_subnet_group = rds.SubnetGroup(
            self,
            "GitProfileDbSubnetGroup",
            description="Subnet group for gitprofile RDS",
            vpc=vpc,
            vpc_subnets=vpc.select_subnets(subnet_type=ec2.SubnetType.PRIVATE_WITH_EGRESS),
            removal_policy=RemovalPolicy.DESTROY,
        )

        db_security_group = ec2.SecurityGroup(
            self,
            "GitProfileDbSecurityGroup",
            vpc=vpc,
            description="Allow PostgreSQL from ECS tasks",
            allow_all_outbound=False,
        )
        db_security_group.add_ingress_rule(
            peer=ec2.Peer.ipv4(vpc.vpc_cidr_block),
            connection=ec2.Port.tcp(5432),
            description="PostgreSQL from VPC",
        )

        database = rds.DatabaseInstance(
            self,
            "GitProfileDatabase",
            engine=rds.DatabaseInstanceEngine.POSTGRES,
            instance_type=ec2.InstanceType.of(
                ec2.InstanceClass.BURSTABLE3, ec2.InstanceSize.MICRO
            ),
            credentials=rds.Credentials.from_generated_secret("gitprofile"),
            database_name="gitprofile",
            vpc=vpc,
            subnet_group=db_subnet_group,
            security_groups=[db_security_group],
            removal_policy=RemovalPolicy.DESTROY,
            deletion_protection=False,
            allocated_storage=20,
            max_allocated_storage=100,
            backup_retention=Duration.days(7),
        )

        # ------------------------------------------------------------------
        # Task Execution Role (for ECS to pull images, write logs, read secrets)
        # ------------------------------------------------------------------
        task_execution_role = iam.Role(
            self,
            "GitProfileTaskExecutionRole",
            assumed_by=iam.ServicePrincipal("ecs-tasks.amazonaws.com"),
            managed_policies=[
                iam.ManagedPolicy.from_aws_managed_policy_name(
                    "service-role/AmazonECSTaskExecutionRolePolicy"
                )
            ],
        )

        github_token_secret.grant_read(task_execution_role)
        openclaw_token_secret.grant_read(task_execution_role)
        database.secret.grant_read(task_execution_role)

        # ------------------------------------------------------------------
        # Task Role (for the Express API to access AWS services)
        # ------------------------------------------------------------------
        task_role = iam.Role(
            self,
            "GitProfileTaskRole",
            assumed_by=iam.ServicePrincipal("ecs-tasks.amazonaws.com"),
        )

        # ------------------------------------------------------------------
        # Fargate Service with Application Load Balancer
        # ------------------------------------------------------------------
        # Build the Docker image from the api-runtime target in root Dockerfile
        docker_image = ecr_assets.DockerImageAsset(
            self,
            "GitProfileDockerImage",
            directory=repo_root,
            file_name="Dockerfile",
            target="api-runtime",
            repository_name="gitprofile",
        )

        # Push to ECR (cdk deploy handles this via docker asset publishing)
        fargate_service = ecs_patterns.ApplicationLoadBalancedFargateService(
            self,
            "GitProfileFargateService",
            cluster=cluster,
            cpu=1024,
            memory_limit_mib=2048,
            desired_count=1,
            public_load_balancer=True,
            protocol=ecs_patterns.ApplicationProtocol.HTTP,
            task_image_options=ecs_patterns.ApplicationLoadBalancedTaskImageOptions(
                image=ecs.ContainerImage.from_docker_image_asset(docker_image),
                container_port=4174,
                task_role=task_role,
                execution_role=task_execution_role,
                environment={
                    "NODE_ENV": "production",
                    "API_HOST": "0.0.0.0",
                    "API_PORT": "4174",
                    "REDDIT_SUBREDDIT": "wallpaper",
                    "VLLM_API_URL": "http://vllm:8000/v1/chat/completions",
                    "VLLM_MODEL": "Qwen/Qwen2.5-1.5B-Instruct",
                },
                secrets={
                    "GITHUB_TOKEN": ecs.Secret.from_secrets_manager(github_token_secret),
                    "VLLM_API_KEY": ecs.Secret.from_secrets_manager(openclaw_token_secret),
                },
                log_driver=ecs.AwsLogDriver(
                    stream_prefix="gitprofile",
                    log_group=log_group,
                ),
            ),
        )

        # Allow ECS tasks to reach RDS
        fargate_service.service.connections.security_groups[0].add_ingress_rule(
            peer=db_security_group,
            connection=ec2.Port.tcp(5432),
            description="Allow RDS from ECS",
        )
        database.connections.allow_from(
            fargate_service.service.connections,
            ec2.Port.tcp(5432),
            "Allow ECS to connect to RDS",
        )

        # Optional: custom domain + certificate
        if domain_name and certificate_arn:
            certificate = acm.Certificate.from_certificate_arn(
                self, "GitProfileCertificate", certificate_arn
            )
            fargate_service.load_balancer.add_listener(
                "GitProfileHttpsListener",
                port=443,
                protocol=elbv2.ApplicationProtocol.HTTPS,
                certificates=[certificate],
            )
            # Route53 alias record would go here if hosted zone exists

        # ------------------------------------------------------------------
        # Outputs
        # ------------------------------------------------------------------
        CfnOutput(
            self,
            "LoadBalancerDns",
            value=fargate_service.load_balancer.load_balancer_dns_name,
            description="DNS name of the Application Load Balancer",
        )
        CfnOutput(
            self,
            "EcrRepositoryUri",
            value=repository.repository_uri,
            description="ECR repository URI for the gitprofile Docker image",
        )
        CfnOutput(
            self,
            "ClusterName",
            value=cluster.cluster_name,
            description="ECS cluster name",
        )
        CfnOutput(
            self,
            "DatabaseEndpoint",
            value=database.db_instance_endpoint_address,
            description="RDS PostgreSQL endpoint",
        )
