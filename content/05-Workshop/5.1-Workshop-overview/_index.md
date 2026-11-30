---
title : "Introduction"
date : 2026-11-29
weight : 1
chapter : false
pre : " <b> 5.1. </b> "
---

#### RoomLedger architecture

![RoomLedger architecture](/images/5-Workshop/RoomLedger-architecture.png)

<div align="center"><i>Figure 5.1: RoomLedger architecture</i></div>

Users load the Angular web app through **Amazon CloudFront** and sign in with **Amazon Cognito**. API requests go through **Amazon API Gateway** (protected by AWS WAF) to the **api Lambda** (.NET 8), which runs in private subnets of an **Amazon VPC**. The api Lambda reads and writes **Amazon RDS for PostgreSQL** with RDS IAM authentication. To publish an event it writes to the **outbox** bucket through the S3 Gateway endpoint, and the outbox bucket sends the event to **Amazon EventBridge**, so the VPC needs no EventBridge endpoint.

Photos are uploaded directly from the browser to the **incoming** bucket with a presigned URL. The S3 "Object Created" event goes through EventBridge to:

- the **photo-ingest** Lambda, then through an **Amazon SQS** queue to the **photo-derive** Lambda (inspection photos); the **evidence-seal** Lambda copies locked photos to the **evidence** bucket with S3 Object Lock;
- the **AWS Step Functions** state machine **read-meter** (meter photos): **meter-prepare** (inside the VPC) → **read-document** (outside the VPC, calls **Amazon Bedrock**) → **meter-persist** (inside the VPC, saves the result to RDS for the landlord to approve).

The **notify** Lambda (outside the VPC) sends emails through **Amazon SES**. **Amazon CloudWatch** collects logs, metrics and alarms and sends alerts through **Amazon SNS**; **AWS CloudTrail**, **Amazon GuardDuty** and **AWS Budgets** cover auditing, threat detection and cost.

#### CDK stacks

Stack names follow **roomledger-{stage}-{name}**:

| Stack | Contents |
|---|---|
| **network** | VPC, private subnets, security group, S3 Gateway endpoint, Cognito Interface endpoint |
| **security** | CloudTrail, GuardDuty, AWS Budgets, GitHub OIDC role |
| **data** | RDS PostgreSQL, **migrate** Lambda |
| **storage** | incoming, outbox, derived and evidence buckets (Object Lock, KMS) |
| **auth** | Cognito user pools **users** and **admins**, **post-confirmation** Lambda |
| **api** | API Gateway (REST, Cognito authorizer, AWS WAF), **api** Lambda |
| **observability** | SNS alarm topic, CloudWatch dashboard and alarms |
| **workflow** | EventBridge rules, SQS queue and DLQ, photo Lambdas |
| **ai** | Step Functions **read-meter**, AI Lambdas, **notify** Lambda |
| **edge** | web bucket and CloudFront (**/api/\*** forwarded to API Gateway) |

#### Workshop steps

1. Install the tools and check the account (5.2).
2. Package the Lambdas, bootstrap CDK and create the GitHub OIDC provider (5.3).
3. Deploy the stacks in order and run the database migration (5.4).
4. Test the API, Cognito, the photo flow and Object Lock, and monitor with CloudWatch (5.5).
5. Clean up every resource, including the ones kept when stacks are deleted (5.6).
6. Review the issues we met and the future work (5.7).

#### Before you start: open AWS Support cases

**Bedrock tokens.** 
New AWS accounts start with a Bedrock quota of **0** requests and **0** tokens per minute for every model, so AI meter reading fails with **ThrottlingException: Too many tokens per day**. Approval can take from a few hours to a few days, so open the request **before** you start the workshop:

1. Open **AWS Support Center → Create case → Service limit increase**.
2. Choose service **Amazon Bedrock**, region **Asia Pacific (Sydney) ap-southeast-2**.
3. Request **Cross-region model inference requests per minute for Anthropic Claude Haiku 4.5** (**L-CCA5DF70**) and **Cross-region model inference tokens per minute for Anthropic Claude Haiku 4.5** (**L-58BE175A**), and explain the use case (reading electricity and water meter photos for a boarding-house management app).

**Amazon SES production access.** New accounts are in the **SES sandbox**: they can only send email to addresses that have been verified in SES. To send notification emails to any tenant or landlord, open **Amazon SES console → Account dashboard → Request production access** (this opens an AWS Support case), choose region **ap-southeast-2**, mail type **Transactional**, and describe how RoomLedger sends emails (meter reading and invoice notifications to users who signed up).

#### Processing flows

Each flow has its own page with a flow diagram, the processing steps, the AWS services used and why, and where it is deployed and tested:

1. [Sign-up flow](5.1.1-sign-up/)
2. [Web app and API request flow](5.1.2-web-api-request/)
3. [Photo upload flow](5.1.3-photo-upload/)
4. [AI meter reading flow](5.1.4-ai-meter-reading/)
5. [Notification email flow](5.1.5-notification-email/)
6. [Inspection lock and evidence seal flow](5.1.6-evidence-seal/)
7. [Monitoring, alarms and budget flow](5.1.7-monitoring-alarms/)
8. [Deployment and database migration flow](5.1.8-deploy-cicd/)