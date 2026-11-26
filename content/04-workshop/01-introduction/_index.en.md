---
title: "4.1 Introduction"
weight: 1
---

RoomLedger architecture

// IMAGE HERE

Users load the Angular web app through Amazon CloudFront and sign in with Amazon Cognito. API requests go through Amazon API Gateway to the API Lambda (.NET 8), which runs in private subnets of an Amazon VPC across two Availability Zones. The API Lambda reads and writes Amazon RDS for PostgreSQL with RDS IAM authentication. To publish an event, it writes the event to the outbox bucket through the S3 Gateway endpoint, and the outbox bucket sends it to Amazon EventBridge, so the VPC needs no EventBridge endpoint.

Photos are uploaded directly from the browser to the incoming bucket. The S3 "Object Created" event goes through EventBridge to the photo-ingest Lambda, then through an Amazon SQS queue to the photo-derive Lambda, which writes previews to the derived bucket. When both sides confirm a record, the evidence-seal Lambda copies the original photos to the evidence bucket, which has S3 Object Lock.

The post-confirmation Lambda writes the new user to RDS and adds them to a Cognito group through the Cognito Interface endpoint. The migrate Lambda only runs at deploy time to apply database migrations.

CDK stacks
Stack names follow roomledger-{stage}-{name}. In this workshop the stage is prod.

roomledger-prod-network - VPC 10.0.0.0/16, 2 private subnets (2 AZs), security group lambda-sg, S3 Gateway endpoint, Cognito Interface endpoint (2 AZs).

roomledger-prod-security - IAM role roomledger-prod-github-deploy for GitHub Actions through OIDC.

roomledger-prod-data - RDS PostgreSQL 16 db.t4g.micro Multi-AZ, 20 GB, IAM authentication, SSL enforced; migrate Lambda.

roomledger-prod-storage - 4 buckets: incoming, outbox, derived, evidence (Object Lock).

roomledger-prod-auth - 2 user pools (users, admins with MFA), post-confirmation Lambda.

roomledger-prod-api - REST API Gateway with a Cognito authorizer, api Lambda.

roomledger-prod-observability - SNS alarm topic, CloudWatch dashboard and 3 alarms.

roomledger-prod-workflow - EventBridge rules (outbox events and new photos), SQS photo queue and DLQ, Lambdas photo-ingest, photo-derive, evidence-seal, render-pdf.

roomledger-prod-edge - S3 web, CloudFront, WAF. It has no resources yet and is not deployed in this workshop.

EdgeStack targets us-east-1 (WAF for CloudFront must live in us-east-1), but the AWS Organization's SCP blocks us-east-1. That is why this workshop always deploys stacks by name and never uses cdk deploy --all.

Workshop overview
Install tools, check the account and quotas (5.2).

Package the Lambdas, bootstrap CDK and create the GitHub OIDC provider (5.3).

Deploy the production stacks one by one and run the database migration (5.4).

Test the API, Cognito, the photo flow, Object Lock and CloudWatch alarms (5.5).

Clean up every resource, including the ones retained when stacks are deleted (5.6).

The workshop takes about 90 minutes. RDS Multi-AZ alone takes about 20–30 minutes to create.
