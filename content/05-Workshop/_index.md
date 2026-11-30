---
title: "Workshop"
date: 2026-11-29
weight: 5
chapter: false
pre: " <b> 5. </b> "
---

# Deploying RoomLedger to AWS with AWS CDK

#### Overview

**RoomLedger** is a serverless boarding-house management app on AWS: landlords and tenants share contracts, move-in photo records locked with S3 Object Lock, monthly electricity and water readings read by **Amazon Bedrock (Claude Haiku 4.5)**, invoices and the end of the tenancy. All infrastructure is written in **AWS CDK (C#)** under **src/infra/RoomLedger.Cdk**, so you do not create resources by hand in the console.

In this workshop you deploy the whole system in **ap-southeast-2 (Sydney)** from source code with Windows PowerShell, test it with cURL and the AWS CLI, monitor it with Amazon CloudWatch, and then clean up every resource.

Key points of the architecture:

+ **VPC with no NAT Gateway** - Lambdas in private subnets reach S3 through a free **Gateway endpoint** and Cognito through an **Interface endpoint**; the AI and email Lambdas run outside the VPC.
+ **RDS for PostgreSQL** - Lambdas sign in with **RDS IAM authentication**, no passwords in code or configuration.
+ **Event-driven** - photos go S3 → EventBridge → SQS / Step Functions → Lambda, with dead-letter queues and CloudWatch alarms.
+ **Tamper-proof evidence** - locked photos are copied to an evidence bucket with **S3 Object Lock**.

#### Content

1. [Introduction](5.1-workshop-overview/)
2. [Prerequisite](5.2-prerequisite/)
3. [Prepare the source and account](5.3-prepare/)
4. [Deploy the stacks](5.4-deploy/)
5. [Test and monitor](5.5-test-monitor/)
6. [Clean up](5.6-clean-up/)
7. [Challenges and future work](5.7-challenges/)
