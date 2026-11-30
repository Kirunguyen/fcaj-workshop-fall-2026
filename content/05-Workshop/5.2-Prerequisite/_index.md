---
title : "Prerequisite"
date : 2026-11-29
weight : 2
chapter : false
pre : " <b> 5.2. </b> "
---

This section checks that your machine and AWS account are ready **before** you deploy anything. Every command here is read-only. The commands are written for **Windows PowerShell**, which is the shell used throughout this workshop.

#### Content

- [IAM permissions](#iam-permissions)
- [Install tools](#install-tools)
- [Configure the AWS CLI](#configure-the-aws-cli)
- [Check existing stacks and GuardDuty](#check-existing-stacks-and-guardduty)
- [Check the Lambda quota](#check-the-lambda-quota)
- [Check Bedrock access](#check-bedrock-access)
- [Summary of the results](#summary-of-the-results)

#### 5.2.1 IAM permissions

For the first deployment (CDK bootstrap, OIDC provider, stack deployment and tests), use an IAM user or role with the permissions below. After that, GitHub Actions deploys through OIDC, and no AWS access keys are stored in GitHub.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "RoomLedgerWorkshop",
      "Effect": "Allow",
      "Action": [
        "apigateway:*", "bedrock:Get*", "bedrock:List*", "bedrock:InvokeModel",
        "budgets:ViewBudget", "ce:Get*", "cloudformation:*", "cloudfront:*", "cloudtrail:Describe*",
        "cloudtrail:Get*", "cloudwatch:*", "cognito-idp:*",
        "ec2:*", "ecr:*", "events:*", "guardduty:Get*", "guardduty:List*", "iam:*", "kms:*",
        "lambda:*", "logs:*", "rds:*", "s3:*", "secretsmanager:*",
        "servicequotas:Get*", "servicequotas:List*", "ses:*", "sns:*", "sqs:*",
        "ssm:*", "states:*", "sts:*", "tag:GetResources", "wafv2:*"
      ],
      "Resource": "*"
    }
  ]
}
```

You also need:

- A team AWS account in region **ap-southeast-2 (Sydney)**. The AWS Organization's SCP blocks other regions.
- An email address to receive CloudWatch alarms and to test Cognito sign-up.
- The origin of the production website (for example **https://app.example.com**). It is used for CORS on the incoming bucket. Stage **prod** requires it; if it is empty or **\***, **cdk synth** fails.

#### 5.2.2 Install tools

Install the following tools and check their versions:

```powershell
dotnet --version
node --version
cdk --version
git --version
aws --version
```

| Tool | Required | Result on our machine |
|---|---|---|
| .NET SDK | 8.0.x (pinned by **global.json**) | 8.0.428 |
| Node.js | 22 or 24 (versions supported by CDK) | v26.13.1 (works, but CDK prints an "untested version" warning) |
| AWS CDK CLI | v2 | 2.1149.0 |
| Git | any recent version | 2.56.1 |
| AWS CLI | v2 | v2 |

If the CDK CLI is missing, install it with:

```powershell
npm install -g aws-cdk
```

**Important:** The packaging scripts in **scripts/** need **bash**. On Windows, the **bash** command in **PATH** often points to **WSL**, which fails if no Linux distribution is installed (**execvpe(/bin/bash) failed**). Use **Git Bash** instead, which comes with Git for Windows.

```powershell
& "C:\Program Files\Git\bin\bash.exe" --version
```

Change the path if Git is installed on another drive (on our machine it is **D:\Program Files\Git\bin\bash.exe**). The first line should be **GNU bash, version 5.x**.

#### 5.2.3 Configure the AWS CLI

1. List the profiles and choose one for the team account:

```powershell
aws configure list-profiles
```

If you have no profile yet, create one with **aws configure** and choose default region **ap-southeast-2**.

2. Set the region for this PowerShell window and check who you are signed in as:

```powershell
$env:AWS_REGION = "ap-southeast-2"
aws sts get-caller-identity --query Arn --output text
```

The result is the ARN of your IAM user or role. **Do not** paste the account number into any document, screenshot or repository. Blur it in screenshots.

#### 5.2.4 Check existing stacks and GuardDuty

1. Check that no RoomLedger stack exists in the region yet:

```powershell
aws cloudformation list-stacks --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE UPDATE_ROLLBACK_COMPLETE --query "StackSummaries[?starts_with(StackName,'roomledger')].StackName" --output table
```

The result should be empty. If you see **roomledger-prod-\*** stacks from an earlier attempt, clean them up first (5.6).

2. Check whether GuardDuty is already turned on:

```powershell
aws guardduty list-detectors
```

A region can have only **one** GuardDuty detector. The **roomledger-prod-security** stack creates a detector with S3 Protection.

- If **DetectorIds** is empty (**[]**, as in our account), deploy normally.
- If a detector already exists, add **-c createGuardDutyDetector=false** to every **cdk** command in 5.3 and 5.4; otherwise the security stack fails. Then turn on S3 Protection on the existing detector in the GuardDuty console.

#### 5.2.5 Check the Lambda quota

```powershell
aws lambda get-account-settings --query "AccountLimit.ConcurrentExecutions"
```

New accounts often have a limit of **10**, which was also the result in our account. AWS always keeps at least 10 executions unreserved, so with a limit of 10 **no** function can have reserved concurrency. That is why the RoomLedger code does not set reserved concurrency. You can still deploy, but request an increase in **Service Quotas → AWS Lambda → Concurrent executions** before the demo. The **roomledger-prod-lambda-throttles** alarm fires when a Lambda is throttled.

#### 5.2.6 Check Bedrock access

AI meter reading uses **Claude Haiku 4.5** through the cross-region inference profile **au.anthropic.claude-haiku-4-5-20251001-v1:0** in Sydney. For Anthropic models, the account must submit the use case form once in **Amazon Bedrock console → Model access**. Make sure you have already opened the AWS Support case for Bedrock tokens described in [5.1](../5.1-workshop-overview/).

Check that the inference profile is available:

```powershell
aws bedrock list-inference-profiles --region ap-southeast-2 --query "inferenceProfileSummaries[?inferenceProfileId=='au.anthropic.claude-haiku-4-5-20251001-v1:0'].[inferenceProfileId,status]" --output text
```

The expected result is **ACTIVE**.

![Prerequisite checks](/images/5-Workshop/5.2.png)

<div align="center"><i>Figure 5.2.1: Prerequisite checks</i></div>

#### 5.2.7 Verify the SES email addresses

RoomLedger sends notification emails through Amazon SES. While the account is in the SES sandbox (see [5.1](../5.1-workshop-overview/)), both the sender and every recipient must be verified. Create an identity for the sender address and for your test address:

```powershell
aws sesv2 create-email-identity --email-identity sender@example.com
aws sesv2 create-email-identity --email-identity tester@example.com
```

AWS sends a verification email to each address; open it and click the link. Then check that **VerifiedForSendingStatus** is **true**:

```powershell
aws sesv2 get-email-identity --email-identity sender@example.com --query VerifiedForSendingStatus
```

The sender address is passed to CDK later with **-c sesSender=...**.

#### 5.2.8 Summary of the results

| Check | Result in our account | Action |
|---|---|---|
| AWS CLI identity | IAM user, region ap-southeast-2 | OK |
| RoomLedger stacks | None | Bootstrap in 5.3.2, deploy in 5.4 |
| GuardDuty | No detector | The security stack creates it |
| Lambda concurrency | 10 | Request an increase before the demo |
| Bedrock inference profile | **ACTIVE** | OK |
| Tools | .NET 8, Node 26, CDK 2, Git, Git Bash | Use Node 22 or 24; use Git Bash for **scripts/** |
