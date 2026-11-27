---
title: "4.1 Introduction"
weight: 1
---

## RoomLedger architecture

![overview](/images/5-Workshop/5.1-Workshop-overview/roomledger-architecture.png)

Users load the Angular web app through **Amazon CloudFront**, which reads it from a private S3 web bucket (Origin Access Control), and sign in with **Amazon Cognito**. CloudFront forwards `/api/*` to **Amazon API Gateway**, so the web app and the API share one domain. The API stage is protected by an **AWS WAF** (Regional) Web ACL. API Gateway invokes the **API Lambda** (.NET 8), which runs in private subnets of an **Amazon VPC** across two Availability Zones. The API Lambda reads and writes **Amazon RDS for PostgreSQL** with RDS IAM authentication. To publish an event, it writes the event to the **outbox** bucket through the S3 Gateway endpoint, and the outbox bucket sends it to **Amazon EventBridge**, so the VPC needs no EventBridge endpoint.

Photos are uploaded directly from the browser to the **incoming** bucket. The S3 "Object Created" event goes through EventBridge to the **photo-ingest** Lambda, then through an **Amazon SQS** queue to the **photo-derive** Lambda, which writes previews to the **derived** bucket. When both sides confirm a record, the **evidence-seal** Lambda copies the original photos to the **evidence** bucket, which has **S3 Object Lock**.

A photo uploaded to the incoming bucket also starts the **read-meter** state machine (**AWS Step Functions**, Standard) through EventBridge. The **meter-prepare** Lambda (in the VPC) checks that the photo is a meter photo waiting for AI and ignores any other photo. The **read-document** Lambda (outside the VPC, because there is no Bedrock endpoint and it does not touch RDS) resizes the photo and calls **Amazon Bedrock** Converse with **Claude Haiku 4.5**. The **meter-persist** Lambda (in the VPC) writes the result to RDS; if Bedrock fails after the retries, the reading is marked `NEEDS_REVIEW` so the landlord can enter it by hand. The model ID and the two meter prompts are stored in **Systems Manager Parameter Store**. If you deploy with a verified SES sender, the **notify** Lambda (outside the VPC) sends emails through **Amazon SES** for business events written to the outbox bucket.

The **post-confirmation** Lambda writes the new user to RDS and adds them to a Cognito group through the Cognito Interface endpoint. The **migrate** Lambda only runs at deploy time to apply database migrations.

## CDK stacks

Stack names follow `roomledger-{stage}-{name}`. In this workshop the stage is `prod`.

- **roomledger-prod-network** - VPC 10.0.0.0/16, 2 private subnets (2 AZs), security group `lambda-sg`, S3 Gateway endpoint, Cognito Interface endpoint (2 AZs).
- **roomledger-prod-security** - IAM role `roomledger-prod-github-deploy` for GitHub Actions through OIDC; CloudTrail trail `roomledger-prod-trail` with S3 data events on the evidence bucket and its own `trail-logs` bucket; GuardDuty detector with S3 Protection; a monthly AWS Budget with an SNS topic.
- **roomledger-prod-data** - RDS PostgreSQL 16 db.t4g.micro Multi-AZ, 20 GB, IAM authentication, SSL enforced; `migrate` Lambda.
- **roomledger-prod-storage** - 4 buckets: incoming, outbox, derived, evidence (Object Lock, encrypted with the customer managed KMS key `alias/roomledger-prod-evidence`).
- **roomledger-prod-auth** - 2 user pools (users, admins with MFA), `post-confirmation` Lambda.
- **roomledger-prod-api** - REST API Gateway with a Cognito authorizer, `api` Lambda, and a WAF Regional Web ACL `roomledger-prod-api-waf` on the API stage with 5 rules (four AWS managed rule groups and a rate limit per IP).
- **roomledger-prod-observability** - SNS alarm topic, CloudWatch dashboard and 13 alarms.
- **roomledger-prod-workflow** - EventBridge rules (outbox events and new photos), SQS photo queue and DLQ, Lambdas `photo-ingest`, `photo-derive`, `evidence-seal`, and the `workflow-dlq-not-empty` alarm.
- **roomledger-prod-ai** - Step Functions state machine `read-meter`, Lambdas `meter-prepare`, `meter-persist`, `read-document` and (only with a verified SES sender) `notify`, Parameter Store parameters, SQS `ai-dlq` and 2 alarms.
- **roomledger-prod-edge** - private S3 web bucket and a CloudFront distribution with Origin Access Control; `/api/*` goes to API Gateway.

That makes **10 stacks**. `EdgeStack` runs in **ap-southeast-2**, the same region as the API. There is no WAF on CloudFront because a CloudFront WAF must live in us-east-1, and the AWS Organization's SCP blocks us-east-1. The API is protected by the Regional WAF instead. All stacks are in one region, so `cdk deploy --all` works; this workshop still deploys them **by name**, in dependency order, so you can check each layer.

## Workshop overview

- Install tools, check the account and quotas (5.2).
- Package the Lambdas, bootstrap CDK and create the GitHub OIDC provider (5.3).
- Deploy the production stacks one by one and run the database migration (5.4).
- Test the API, Cognito, the photo flow, Object Lock and CloudWatch alarms (5.5).
- Clean up every resource, including the ones retained when stacks are deleted (5.6).

The workshop takes about 90 minutes. RDS Multi-AZ alone takes about 20–30 minutes to create.
