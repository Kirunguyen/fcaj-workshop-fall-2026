---
title: "4.5.1 Bootstrap CDK and Create the GitHub OIDC Provider"
weight: 5
---

This section handles the preparation of your AWS account environment. We will use the AWS Management Console for almost all verification and configuration steps.

> [!NOTE]
> The CDK CLI requirement: Because the RoomLedger infrastructure is written as code using AWS CDK, the actual deployment of resources (cdk deploy) must be run from your local terminal. You cannot create a CDK app through the AWS Console.

## Bootstrap CDK

Bootstrapping creates the CDKToolkit stack (an S3 bucket for assets and IAM roles). Do this once per account and region from your terminal:

```bash
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
cdk bootstrap aws://$ACCOUNT_ID/ap-southeast-2
```

## Verify the Bootstrap (Console)

1. Open the AWS Management Console.

2. In the search bar at the top, type `CloudFormation` and select it.

3. In the left navigation pane, choose **Stacks**.

4. Verify that the `CDKToolkit` stack exists and its status is **CREATE_COMPLETE**.

![alt text](/assets/4.5.1-image1.png)

## Create the GitHub OIDC Provider (Console)

The SecurityStack requires an existing OIDC provider for GitHub Actions to deploy securely without access keys.

1. In the AWS Console search bar, type `IAM` and select it.

2. In the left navigation pane, choose **Identity providers**.

3. Click Add provider.

4. Configure the provider:

   - Provider type: OpenID Connect

   - Provider URL: <https://token.actions.githubusercontent.com>

   - Audience: sts.amazonaws.com

   ![alt text](/assets/4.5.1-image2.png)

5. Click Add provider.
