---
title: "4.5 AWS Services & Deployment"
weight: 5
---

This section handles the deployment, configuration, and verification of all AWS resources. We will use the AWS Management Console for almost all verification and configuration steps.

> [!NOTE]
> **The CDK CLI requirement:** Because the RoomLedger infrastructure is written as code using AWS CDK, the actual deployment of resources (`cdk deploy`) must be run from your local terminal. You cannot create a CDK app through the AWS Console.

## 4.5.1 Bootstrap CDK and Create the GitHub OIDC Provider

### Bootstrap CDK

Bootstrapping creates the `CDKToolkit` stack (an S3 bucket for assets and IAM roles). Do this once per account and region from your terminal:

```bash
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
cdk bootstrap aws://$ACCOUNT_ID/ap-southeast-2
```

### Verify the Bootstrap (Console)

1. Open the **AWS Management Console**.
2. In the search bar at the top, type `CloudFormation` and select it.
3. In the left navigation pane, choose **Stacks**.
4. Verify that the `CDKToolkit` stack exists and its status is `CREATE_COMPLETE`.

### Create the GitHub OIDC Provider (Console)

The `SecurityStack` requires an existing OIDC provider for GitHub Actions to deploy securely without access keys.

1. In the AWS Console search bar, type `IAM` and select it.
2. In the left navigation pane, choose **Identity providers**.
3. Click **Add provider**.
4. Configure the provider:
   - **Provider type:** OpenID Connect
   - **Provider URL:** `https://token.actions.githubusercontent.com`
   - **Audience:** `sts.amazonaws.com`
5. Click **Add provider**.

## 4.5.2 Deploy Network and Security

### Deploy the stacks

Run the following from your terminal in the `src/infra/RoomLedger.Cdk` directory. (Type `y` when prompted to confirm IAM changes).

```bash
export AWS_REGION=ap-southeast-2
export WEB_ORIGIN=https://<prod web domain>
export CTX="-c stage=prod -c webOrigin=$WEB_ORIGIN"

cdk deploy roomledger-prod-network roomledger-prod-security $CTX
```

### Verify the VPC and Endpoints (Console)

1. In the AWS Console search bar, type `VPC` and select it.
2. In the left navigation pane, verify there are **no** NAT Gateways and **no** Internet Gateways attached to your `roomledger-prod` VPC.
3. In the left navigation pane, choose **Endpoints**.
4. Filter or look for the two endpoints created:
   - `com.amazonaws.ap-southeast-2.s3` (Type: Gateway)
   - `com.amazonaws.ap-southeast-2.cognito-idp` (Type: Interface)
   - _Note: The Cognito endpoint should show 2 subnets and a security group `roomledger-prod-lambda-sg`._

### Verify the GitHub OIDC Role (Console)

1. In the IAM Console, choose **Roles** in the left navigation pane.
2. Search for and click on `roomledger-prod-github-deploy`.
3. On the **Trust relationships** tab, click **Edit trust policy**.
4. Verify that the `Condition` blocks the role from being assumed by anything other than the `main` branch of your repository (`repo:TuanRus/RoomLedger:ref:refs/heads/main`).

## 4.5.3 Deploy Data and Run the Migration

### Deploy RDS

Deploy the database stack. _Note: RDS Multi-AZ takes about 20–30 minutes to create._

```bash
cdk deploy roomledger-prod-data $CTX
```

### Verify RDS Configuration (Console)

1. In the AWS Console search bar, type `RDS` and select it.
2. In the left navigation pane, choose **Databases**.
3. Click on the `roomledger-prod` database.
4. Review the **Configuration** tab. Verify the following:
   - **Instance class:** `db.t4g.micro`
   - **Multi-AZ:** `Yes`
   - **Storage:** `20 GiB`
   - **IAM DB authentication:** `Enabled`
   - **Publicly accessible:** `No`
   - **Encryption:** `Enabled`
   - **Deletion protection:** `Enabled`

### Run the Migration

The database starts empty. You must generate the EF Core migration script locally, wrap it in JSON, and invoke the `migrate` Lambda.

1. From your repository root, generate the script:

```bash
ROOMLEDGER_DB="Host=localhost;Database=design;Username=postgres;Password=postgres" \
dotnet ef migrations script --idempotent --no-transactions \
  --project src/backend/src/RoomLedger.Infrastructure \
  --startup-project src/backend/src/RoomLedger.Infrastructure \
  -o migrate.sql
```

1. Wrap it in JSON and invoke the Lambda:

```bash
jq -Rs '{Sql: .}' migrate.sql > migrate-payload.json
aws lambda invoke --function-name roomledger-prod-migrate \
  --cli-binary-format raw-in-base64-out --cli-read-timeout 180 \
  --payload file://migrate-payload.json migrate-out.json
```

1. Check `migrate-out.json` to ensure it returned `"OK"`.

> [!NOTE]
> **Alternative Console Testing:** You can technically paste the contents of `migrate-payload.json` into the **Test** tab of the Lambda in the AWS Console. However, EF Core migration scripts are often too large for the console's inline JSON editor. Using the CLI here is highly recommended.

## 4.5.4 Deploy Storage, Auth, and API

### Deploy the stacks

```bash
cdk deploy roomledger-prod-storage roomledger-prod-auth roomledger-prod-api $CTX
```

### Verify S3 Buckets (Console)

1. In the AWS Console search bar, type `S3` and select it.
2. You will see four buckets named `roomledger-prod-incoming-{account-id}`, `-outbox-`, `-derived-`, and `-evidence-`.
3. Click on the **evidence** bucket. Go to the **Properties** tab.
4. Scroll down to **Object Lock** and verify it is **Enabled** with a default retention of `GOVERNANCE` for 365 days.
5. Go to the **Permissions** tab for all four buckets and verify **Block all public access** is set to `On`.

### Verify Cognito (Console)

1. In the AWS Console search bar, type `Cognito` and select it.
2. Click on the `roomledger-prod-admins` user pool.
3. Go to the **Sign-in experience** tab and verify **Multi-factor authentication (MFA)** is set to `Required` (or `On`).
4. Go to the **Sign-up** tab and verify **Self-service sign-up** is disabled (Admin-only creation).

> [!NOTE]
> **Retrieving values for the Frontend:** We need `USERS_POOL`, `USERS_CLIENT`, and `API_URL` for later chapters.
>
> - You can find `USERS_POOL` under **Cognito > User pools**.
> - You can find `USERS_CLIENT` under **Cognito > User pools > roomledger-prod-users > App integration > App clients**.
> - You can find `API_URL` under **API Gateway > APIs > roomledger-prod-api > Stages > prod**.

## 4.5.5 Deploy Observability and Workflow

### Deploy the stacks

```bash
cdk deploy roomledger-prod-observability roomledger-prod-workflow $CTX
```

### Subscribe to Alarms (Console)

1. In the AWS Console search bar, type `SNS` and select it.
2. In the left navigation pane, choose **Topics**.
3. Click on `roomledger-prod-alarms`.
4. Click **Create subscription**.
5. Configure the subscription:
   - **Protocol:** Email
   - **Endpoint:** `<your email address>`
6. Click **Create subscription**.
7. Check your email inbox for a message from **AWS Notifications** and click **Confirm subscription**.

### Verify Event Flow (Console)

1. In the AWS Console search bar, type `EventBridge` and select it.
2. In the left navigation pane, choose **Rules**.
3. Verify there are 4 rules prefixed with `roomledger-prod-workflow` and that they are in the `ENABLED` state.
4. In the AWS Console search bar, type `SQS` and select it.
5. Verify the presence of `roomledger-prod-photo-queue` and `roomledger-prod-workflow-dlq`.

### Verify CloudWatch Alarms (Console)

1. In the AWS Console search bar, type `CloudWatch` and select it.
2. In the left navigation pane, choose **Alarms > All alarms**.
3. Verify you have 4 alarms (`api-5xx`, `lambda-throttles`, `rds-free-storage`, and `workflow-dlq-not-empty`) and that their state is `OK`.

## 4.5.6 Test and Monitor

### Test the API

The health endpoint requires no token. Open a terminal and run:

```bash
curl -s ${API_URL}api/v1/health
```

_(Expected: `{"success":true,"message":"ok"}`)_

### Test Cognito Sign-up (Console)

1. Go to **Cognito** in the console.
2. Select the `roomledger-prod-users` pool.
3. Go to the **Users** tab and click **Create user**.
4. Enter an email address (e.g., `test@example.com`) and a password (e.g., `Roomledger#2026`).
5. Uncheck **Mark phone number as verified** (if required by your pool settings). Click **Create user**.
6. Click on the newly created user. Verify they are automatically added to the `landlord` group (under the **Group memberships** tab).

> [!NOTE]
> Because the `post-confirmation` Lambda runs in a private VPC subnet, it will attempt to write to RDS and add the user to the group behind the scenes. If the group membership doesn't appear immediately, wait a few seconds and refresh.

### Test Photo Flow and Object Lock

1. **S3 Upload (Console):**
   - Go to **S3** and open the `roomledger-prod-incoming` bucket.
   - Click **Upload**, add a small `test.txt` file, and click **Upload**.
   - _Wait 30 seconds._
   - Go to **CloudWatch > Log groups > `/aws/lambda/roomledger-prod-photo-ingest`**. Open the latest log stream to verify the "Object Created" event was received (it will log "Bỏ qua object không có bản ghi photo").

2. **Object Lock Verification (Console):**
   - Go to **S3** and open the `roomledger-prod-evidence` bucket.
   - Click **Upload**, add a file named `k3.txt`, and click **Upload**.
   - Click the **Show versions** toggle in the S3 object viewer.
   - Click the three dots (`...`) next to `k3.txt` and select **Delete**.
   - The console should return an **AccessDenied** error, proving Object Lock is protecting the file.

### Monitor via Dashboard

1. Go to **CloudWatch** in the console.
2. In the left navigation pane, choose **Dashboards**.
3. Click on `roomledger-prod`. Verify that API metrics, Lambda invocations, and RDS metrics are populating.

> [!NOTE]
> **Testing an Alarm:** To force an alarm without writing a script, you can go to **CloudWatch > All alarms**, select the `roomledger-prod-api-5xx` alarm, click **Actions**, and choose **Set state**. Manually set it to `ALARM` to verify the SNS email triggers. Wait 5 minutes, and CloudWatch will naturally revert it to `OK`. _(Note: AWS may have deprecated the "Set state" console button in favor of metric injection. If you don't see it, you can skip this check)._
