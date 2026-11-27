---
title: "4. Workshop"
weight: 4
---

## Overview

**RoomLedger** is a serverless boarding-house management app on AWS. All infrastructure is written in **AWS CDK (C#)** under `src/infra/RoomLedger.Cdk` in the repository, so you do not create resources by hand in the console.

In this workshop you will deploy the **production** environment in **ap-southeast-2 (Sydney)** from source code, test it with cURL and the AWS CLI, monitor it with CloudWatch, and then clean up every resource. Key points of the architecture:

- **VPC with no NAT Gateway** - Lambdas in private subnets reach S3 through a **Gateway endpoint** and Cognito through an **Interface endpoint** in each of the 2 AZs. There are no EventBridge or Secrets Manager endpoints.
- **RDS for PostgreSQL Multi-AZ** - Lambdas sign in with **RDS IAM authentication**, no passwords. Secrets Manager only holds the RDS master password created by CDK.
- **S3 Object Lock** - evidence photos are copied to the evidence bucket, where nobody can change or delete them during the retention period.
- **Event-driven** - the API Lambda writes events to an **S3 outbox** bucket, and S3 sends them to EventBridge; photos flow S3 → EventBridge → SQS → photo-processing Lambda, with a dead-letter queue and alarms.
- **AI meter reading** - a meter photo starts an **AWS Step Functions** state machine that reads the meter with **Amazon Bedrock** (Claude Haiku 4.5); optional email notifications go through **Amazon SES**.
- **One web domain** - **Amazon CloudFront** serves the web app from a private S3 bucket and forwards `/api/*` to API Gateway, which is protected by **AWS WAF**.
- **Security and cost guardrails** - a customer managed **KMS** key for evidence, **CloudTrail** data events, **GuardDuty** and an **AWS Budget**.
