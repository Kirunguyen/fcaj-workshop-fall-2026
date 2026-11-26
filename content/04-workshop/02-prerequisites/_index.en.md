---
title: "4.2 Prerequisites"
weight: 2
---

IAM permissions
Use an IAM user or role with the following permissions for the first deployment (CDK bootstrap, OIDC provider, stack deployment and tests). After that, GitHub Actions deploys through OIDC and no AWS access keys are stored in GitHub.

json
{
"Version": "2012-10-17",
"Statement": [
{
"Sid": "RoomLedgerWorkshop",
"Effect": "Allow",
"Action": [
"apigateway:_",
"bedrock:Get_",
"bedrock:List*",
"ce:Get*",
"cloudformation:_",
"cloudwatch:_",
"cognito-idp:_",
"ec2:_",
"ecr:_",
"events:_",
"iam:_",
"kms:_",
"lambda:_",
"logs:_",
"rds:_",
"s3:_",
"secretsmanager:_",
"sns:_",
"sqs:_",
"ssm:_",
"sts:_",
"tag:GetResources"
],
"Resource": "_"
}
]
}
You also need:

A team AWS account in region ap-southeast-2 (Sydney). The AWS Organization's SCP blocks ap-southeast-1, us-east-1 and other regions.

An email address to receive CloudWatch alarms and to test Cognito sign-up.

The origin of the production website (for example <https://app.example.com>), used for CORS on the incoming bucket. Stage prod requires it; if it is empty or *, cdk synth fails.

Install tools
Install the following tools on your machine:

Git - git --version

AWS CLI v2 - aws --version

.NET SDK 8.0.x (pinned by global.json) - dotnet --version

Node.js 20 or later - node --version

AWS CDK CLI v2 - cdk --version

jq - jq --version

Install the AWS CDK CLI:

bash
npm install -g aws-cdk
Use .NET 8 exactly. EF Core and Npgsql 9.x install on net8.0 without any error, so the repository includes a toolchain check script (5.3.1).

Configure the AWS CLI
Configure a profile for the team account with default region ap-southeast-2:

bash
aws configure --profile roomledger
export AWS_PROFILE=roomledger
export AWS_REGION=ap-southeast-2
Check your identity. You will use the account number when bootstrapping; do not write it into any document or repository.

bash
aws sts get-caller-identity --query Account --output text
Check the Lambda quota and Bedrock access
The code does not set reserved concurrency because the account quota may be low. Check the current limit:

bash
aws lambda get-account-settings --query "AccountLimit.ConcurrentExecutions"
If the result is 10, you can still deploy, but request an increase in Service Quotas before the demo. The roomledger-prod-lambda-throttles alarm fires when a Lambda is throttled.

AI meter reading uses Claude Haiku 4.5 through the inference profile au.anthropic.claude-haiku-4-5-20251001-v1:0 in Sydney. For Anthropic models, the account must submit the use case form once in the Amazon Bedrock console → Model access. Check that the inference profile is available:

bash
aws bedrock list-inference-profiles --query "inferenceProfileSummaries[?contains(inferenceProfileId,'haiku-4-5')].inferenceProfileId"
<https://images/5-Workshop/5.2-Prerequisite/bedrock-model-access.png>
