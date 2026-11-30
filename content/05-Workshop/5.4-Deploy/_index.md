---
title : "Deploy the stacks"
date : 2026-11-29
weight : 4
chapter : false
pre : " <b> 5.4. </b> "
---

#### Choose the stage: 1 AZ (dev) or 2 AZ (prod)

The same CDK code builds two layouts. Pick one with the **stage** context value:

- **1 AZ → stage=dev**: cheaper and easy to clean up. Use it for the demo and for following this workshop.
- **2 AZ → stage=prod**: high availability, exactly as in the architecture diagram.

| | **dev** (1 AZ) | **prod** (2 AZ) |
|---|---|---|
| Stack names | **roomledger-dev-\*** | **roomledger-prod-\*** |
| Cognito Interface endpoint | 1 AZ | 2 AZ |
| RDS PostgreSQL | Single-AZ, backup 1 day, no deletion protection | Multi-AZ, backup 7 days, deletion protection |
| Evidence bucket Object Lock | GOVERNANCE, 1 day | GOVERNANCE, 365 days |
| Buckets, user pools, log groups when the stack is deleted | Deleted (**DESTROY**, auto-delete objects), **except the evidence bucket and its KMS key**, which are always kept (**RETAIN**) | Kept (**RETAIN**), clean up by hand |
| GitHub OIDC role accepts | branch **develop** | branch **main** |

The screenshots in 5.4 come from our deployment with **stage=dev**. For **prod**, run the same commands with **$STAGE = "prod"**.

#### Shared variables

Open PowerShell in **src\infra\RoomLedger.Cdk** and set these variables once. Every command in 5.4 uses them.

```powershell
cd src\infra\RoomLedger.Cdk
$env:AWS_REGION = "ap-southeast-2"
$env:JSII_SILENCE_WARNING_UNTESTED_NODE_VERSION = "1"
$STAGE = "dev"     # 1 AZ; use "prod" for 2 AZ
$CTX = @("-c","stage=$STAGE","-c","webOrigin=https://example.com","-c","budgetAlertEmail=<email for alerts>","-c","monthlyBudgetUsd=100","-c","sesSender=<verified SES email>")
```

- **webOrigin**: origin of the web app, used for CORS and for links in emails. It is required for **prod**, and for **dev** when **sesSender** is set.
- **budgetAlertEmail** and **monthlyBudgetUsd**: AWS Budgets sends an email when spending passes the limit.
- **sesSender**: an address already verified in SES (see 5.2).

#### Deployment order

Deploy the stacks **by name**, in this order, and never with **cdk deploy --all**:

1. [Network and Security](5.4.1-network-security/)
2. [Data and the database migration](5.4.2-data/)
3. [Storage, Auth and Api](5.4.3-storage-auth-api/)
4. [Observability, Workflow and AI](5.4.4-observability-workflow-ai/)
5. [Edge (CloudFront)](5.4.5-edge/)
