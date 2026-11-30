---
title : "Bootstrap CDK and create the OIDC provider"
date : 2026-11-29
weight : 2
chapter : false
pre : " <b> 5.3.2 </b> "
---

#### 5.3.2.1 Bootstrap CDK

Bootstrapping creates the **CDKToolkit** stack: an S3 bucket for assets (Lambda packages, templates) and the IAM roles CDK uses to deploy. Do it once per account and region.

1. Save the account number in a variable. Do not print it or write it into any document:

```powershell
$env:AWS_REGION = "ap-southeast-2"
$ACCOUNT_ID = aws sts get-caller-identity --query Account --output text
```

2. Bootstrap the Sydney region:

```powershell
cdk bootstrap "aws://$ACCOUNT_ID/ap-southeast-2"
```

The last line should be **Environment aws://&lt;account&gt;/ap-southeast-2 bootstrapped**. If the region was already bootstrapped, it ends with **(no changes)**.

3. Check that the **CDKToolkit** stack is **CREATE_COMPLETE**:

```powershell
aws cloudformation describe-stacks --stack-name CDKToolkit --query "Stacks[0].StackStatus"
```

#### 5.3.2.2 Create the GitHub OIDC provider

**roomledger-prod-security** creates the role **roomledger-prod-github-deploy**, which GitHub Actions assumes through OIDC, and only for tokens from the **main** branch of the repository. This way no AWS access key is stored in GitHub. Each account has only **one** provider for **token.actions.githubusercontent.com**.

1. Check whether the account already has the provider:

```powershell
aws iam list-open-id-connect-providers
```

2. If the list is empty, or no ARN ends with **oidc-provider/token.actions.githubusercontent.com**, create it:

```powershell
aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com --client-id-list sts.amazonaws.com --query OpenIDConnectProviderArn
```

If the provider already exists, skip this step: creating it twice fails with **EntityAlreadyExists**.

#### 5.3.2.3 List the stacks of stage prod

```powershell
cd src\infra\RoomLedger.Cdk
cdk list -c stage=prod -c webOrigin=https://example.com
```

You should see 10 stacks: **roomledger-prod-network**, **-security**, **-data**, **-storage**, **-auth**, **-api**, **-observability**, **-workflow**, **-ai** and **-edge**. Replace **https://example.com** with the real origin of the production website when you have one.

![Bootstrap, OIDC and cdk list](/images/5-Workshop/5.3.2-bootstrap-oidc.png)

<div align="center"><i>Figure 5.3.2.1: Bootstrap, OIDC and cdk list</i></div>

**Note:** On Node.js versions that CDK has not tested yet (for example v26), every **cdk** command prints a large warning box. It does not break anything, but use **Node.js 22 or 24** as listed in 5.2. To hide the box, run **$env:JSII_SILENCE_WARNING_UNTESTED_NODE_VERSION = "1"**.

The account is ready to deploy.
