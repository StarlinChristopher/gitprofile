#!/usr/bin/env python3
"""GitProfile CDK Application — AWS.

Deploys the existing Dockerized Express API (server/ on port 4174) to AWS
ECS Fargate with Application Load Balancer, RDS PostgreSQL, and Secrets Manager.

This is infrastructure-as-code for the gitprofile project. It does NOT create
a second backend — it provisions cloud resources for the existing Express API.
"""

import aws_cdk as cdk
from gitprofile_stack import GitProfileStack

app = cdk.App()

GitProfileStack(
    app,
    "GitProfileStack",
    description="GitProfile portfolio infrastructure on AWS ECS Fargate",
    env=cdk.Environment(
        account=app.node.try_get_context("account"),
        region=app.node.try_get_context("region") or "us-east-1",
    ),
)

app.synth()
