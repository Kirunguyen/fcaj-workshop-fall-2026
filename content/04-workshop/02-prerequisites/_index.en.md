---
title: "4.2 Prerequisites"
weight: 2
---

## IAM permissions

Use an IAM user or role with the following permissions for the first deployment (CDK bootstrap, OIDC provider, stack deployment and tests). After that, GitHub Actions deploys through OIDC and no AWS access keys are stored in GitHub.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "RoomLedgerWorkshop",
      "Effect": "Allow",
      "Action": [
        "apigateway:*",
        "bedrock:Get*",
        "bedrock:List*",
        "budgets:*",
        "ce:Get*",
        "cloudformation:*",
        "cloudfront:*",
        "cloudtrail:*",
        "cloudwatch:*",
        "cognito-idp:*",
        "ec2:*",
        "ecr:*",
        "events:*",
        "guardduty:*",
        "iam:*",
        "kms:*",
        "lambda:*",
        "logs:*",
        "rds:*",
        "s3:*",
        "secretsmanager:*",
        "ses:*",
        "sns:*",
        "sqs:*",
        "ssm:*",
        "states:*",
        "sts:*",
        "tag:GetResources",
        "wafv2:*"
      ],
      "Resource": "*"
    }
  ]
}
```

![IAM policy](/assets/4.2-iam_policy.png)

![IAM user](/assets/4.2-iam_user.png)
You also need:

- A team AWS account in region **ap-southeast-2 (Sydney)**
- The origin of the production website, used for CORS on the incoming bucket and for the links in emails. Stage `prod` requires it; if it is empty or `*`, `cdk synth` fails. The real origin is the **CloudFront domain** of the edge stack (`https://<id>.cloudfront.net`), which only exists after you deploy that stack in 5.4.5. Until then you use a temporary `https://` origin and switch to the CloudFront domain at the end of 5.4.5.
- An email address for AWS Budgets alerts (passed as `budgetAlertEmail`; never commit it to the repository).
- Optional, for email notifications: a sender address and a test recipient address that you can verify in SES (see below).

## Install tools

Install the following tools on your machine:

- **Git** - `git --version`
- **AWS CLI v2** - `aws --version`
- **.NET SDK 8.0.x** (pinned by `global.json`) - `dotnet --version`
- **Node.js 20 or later** - `node --version`
- **AWS CDK CLI v2** - `cdk --version`
- **jq** - `jq --version`

Use **.NET 8** exactly. EF Core and Npgsql 9.x install on net8.0 without any error, so the repository includes a toolchain check script (5.3.1).

![tools setup](/assets/4.2-tools.png)

## Configure the AWS CLI

1. Configure a profile for the team account with default region `ap-southeast-2`:

   ```bash
   aws configure --profile roomledger-bootstrap
   ```

   ![profile setup](/assets/4.2-profile_setup.png)

2. Check your identity. You will use the account number when bootstrapping.

   ```bash
   export AWS_PROFILE=roomledger-bootstrap
   export AWS_REGION=ap-southeast-2

   aws sts get-caller-identity --output table
   ```

   ![identity Check](/assets/4.2-identity_check.png)

## Check the Lambda quota and Bedrock access

# NEEDS ALIGN HERE

1. The code does not set reserved concurrency because the account quota may be low. Check the current limit:

```bash
aws lambda get-account-settings --query "AccountLimit.ConcurrentExecutions"
```

- If the result is **10**, you can still deploy, but request an increase in **Service Quotas** before the demo. The `roomledger-prod-lambda-throttles` alarm fires when a Lambda is throttled.

1. AI meter reading uses **Claude Haiku 4.5** through the inference profile `au.anthropic.claude-haiku-4-5-20251001-v1:0` in Sydney. For Anthropic models, the account must submit the use case form once in the **Amazon Bedrock console** → **Model access**. Check that the inference profile is available:

```bash
aws bedrock list-inference-profiles --query "inferenceProfileSummaries[?contains(inferenceProfileId,'haiku-4-5')].inferenceProfileId"
```

![Bedrock model access](/images/5-Workshop/5.2-Prerequisite/bedrock-model-access.png)

- The `au.*` inference profile routes requests between ap-southeast-2 and ap-southeast-4. If the Organization's SCP blocks ap-southeast-4, Converse is denied; ask the account owner to allow it, or use another model with `-c aiModelId=...` (the Bedrock policy in `AiStack` must match the new model family).

## Verify SES identities (optional)

The **notify** Lambda is only created when you deploy with `-c sesSender=<verified address>`. A new SES account is in the **sandbox**: it can only send to verified addresses. The stack does not create identities and never stores an address, so verify the sender and a test recipient yourself:

```bash
aws sesv2 create-email-identity --email-identity <sender address> --region ap-southeast-2
aws sesv2 create-email-identity --email-identity <test recipient address> --region ap-southeast-2
```

Each address receives a verification email; open the link in it. Without a verified sender you can still deploy the AI stack; it just has no `notify` Lambda.
