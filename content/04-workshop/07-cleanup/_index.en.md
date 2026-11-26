---
title: "4.7 Cleanup"
weight: 7
---

Congratulations on completing this workshop! In this workshop you:

- Deployed the RoomLedger production infrastructure with AWS CDK: VPC without NAT, S3 Gateway and Cognito Interface endpoints, S3 outbox, RDS Multi-AZ, S3 Object Lock, Cognito, API Gateway, EventBridge, SQS and Lambda.
- Ran the database migration through a Lambda inside the VPC.
- Tested the API, the event flow and Object Lock, and monitored with CloudWatch.

The Cognito Interface endpoint and RDS Multi-AZ are billed per hour, so clean up as soon as you no longer need the environment.

> [!IMPORTANT]
> In stage `prod`, some resources are **retained** when stacks are deleted to avoid data loss: all four S3 buckets, both Cognito user pools, the Workflow log groups and the final RDS snapshot. The steps below remove those too.

### 7.1 Turn off RDS deletion protection (Console)

CDK will fail to delete the database if deletion protection is enabled.

1. Go to **RDS** in the AWS Console and choose **Databases**.
2. Select `roomledger-prod`, click **Modify**.
3. Scroll down to **Deletion protection** and uncheck **Enable deletion protection**.
4. Choose **Apply immediately** and click **Modify**.

### 7.2 Destroy the Stacks (Terminal)

Run from your `src/infra/RoomLedger.Cdk` directory. _Keep your `artifacts/` folder intact because CDK needs to synthesize the app before destroying it._

```bash
export AWS_REGION=ap-southeast-2
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export CTX="-c stage=prod -c webOrigin=https://<prod web domain>"

cdk destroy roomledger-prod-workflow roomledger-prod-observability roomledger-prod-api \
  roomledger-prod-auth roomledger-prod-storage roomledger-prod-data \
  roomledger-prod-security roomledger-prod-network $CTX --force
```

_(Note: The network stack can take 20–40 minutes to delete while AWS removes the Lambda network interfaces from the subnets)._

### 7.3 Delete Retained S3 Buckets (Console)

1. Go to **S3** in the AWS Console.
2. For the `incoming`, `outbox`, and `derived` buckets:
   - Select the bucket, click **Empty**, and confirm.
   - Then select the bucket, click **Delete**, type the bucket name, and confirm.
3. For the `evidence` bucket (Object Lock):
   - Select the bucket, click **Empty**.
   - **Check the box** that says "Also delete all versions" (if prompted).
   - Note: If the console blocks you due to Object Lock Governance mode, you must use the CLI loop from the original document:

     ```bash
     export EVIDENCE=roomledger-prod-evidence-$ACCOUNT_ID
     while true; do
       aws s3api list-object-versions --bucket $EVIDENCE --max-items 500 --output json \
         | jq '{Objects: ([.Versions[]?, .DeleteMarkers[]?] | map({Key, VersionId}))}' > del.json
       [ "$(jq '.Objects | length' del.json)" -eq 0 ] && break
       aws s3api delete-objects --bucket $EVIDENCE --delete file://del.json --bypass-governance-retention
     done
     aws s3api delete-bucket --bucket $EVIDENCE
     ```

   - Once empty, select the bucket, click **Delete**, type the name, and confirm.

### 7.4 Delete Retained Cognito Pools (Console)

1. Go to **Cognito** in the AWS Console.
2. Select `roomledger-prod-users` and click **Delete**. Confirm.
3. Select `roomledger-prod-admins` and click **Delete**. Confirm.

### 7.5 Delete Final RDS Snapshot (Console)

1. Go to **RDS** in the AWS Console.
2. In the left navigation pane, choose **Snapshots**.
3. Select the `roomledger-prod` manual snapshot, click **Actions**, and choose **Delete snapshot**.

### 7.6 Delete Log Groups and Secrets (Console)

1. Go to **CloudWatch** > **Log groups**.
2. Search for `/aws/lambda/roomledger-prod-`, select all, click **Actions**, and choose **Delete log group(s)**.
3. Go to **Secrets Manager**.
4. Select the `roomledger` database secret, click **Actions**, and choose **Delete secret**. Use the default 7-day waiting period or select **Force delete** without recovery.

### 7.7 Delete CDK Toolkit and OIDC Provider (Console)

_Only do this if no other project in this account is using CDK or GitHub Actions._

1. Go to **IAM** > **Identity providers**, select `github`, and click **Delete**.
2. Go to **CloudFormation**, select the `CDKToolkit` stack, and click **Delete**.
   _(Note: You must empty the `cdk-hnb659fds-assets-...` bucket in S3 first)._

```

```
