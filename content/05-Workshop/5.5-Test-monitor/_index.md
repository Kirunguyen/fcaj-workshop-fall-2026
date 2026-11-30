---
title : "Test and monitor"
date : 2026-11-29
weight : 5
chapter : false
pre : " <b> 5.5. </b> "
---

Use the variables from 5.4 (**$STAGE**, **$env:AWS_REGION**) in the same PowerShell window.

```powershell
$ACCOUNT_ID = aws sts get-caller-identity --query Account --output text
$WEB_URL = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-edge --query "Stacks[0].Outputs[?OutputKey=='WebUrl'].OutputValue" --output text
```

#### 5.5.1 API and access control

```powershell
curl.exe -s -w "  HTTP %{http_code}`n" "$WEB_URL/api/v1/health"
curl.exe -s -o NUL -w "HTTP %{http_code}`n" "$WEB_URL/api/v1/tenancies"
```

| Request | Expected |
|---|---|
| **GET /api/v1/health** | **{"success":true,"message":"ok"}**, HTTP 200 |
| **GET /api/v1/tenancies** without a token | HTTP 401: the Cognito authorizer rejects it |

#### 5.5.2 Sign up with Cognito

1. Open **$WEB_URL**, choose **Đăng ký** and create a landlord account. Cognito emails a verification code; enter it to confirm.
2. Check that the user exists and is confirmed:

```powershell
$POOL = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-auth --query "Stacks[0].Outputs[?OutputKey=='UsersPoolId'].OutputValue" --output text
aws cognito-idp list-users --user-pool-id $POOL --query "Users[].[Username,UserStatus]" --output table
```

The first API call after sign-in creates the user profile in RDS (the **post-confirmation** Lambda also adds the user to the right group).

**Note:** While the account is in the **SES sandbox**, emails (invites, invoices) only reach addresses verified in SES. Verify the test addresses first with **aws sesv2 create-email-identity --email-identity &lt;email&gt;** and click the link in each inbox, or request production access (see 5.1).

#### 5.5.3 End-to-end flow in the web app

As the landlord: create a property and a room, create a contract with a deposit and upload the scan, take the two opening meter photos (the AI fills in the numbers), and invite the tenant. As the tenant: accept the invite, check the contract and the opening readings, transfer the deposit and upload the transfer screenshot. As the landlord: mark the deposit invoice paid; the contract becomes active.

Follow the photo flow on AWS while you do it:

```powershell
$SM = aws stepfunctions list-state-machines --query "stateMachines[?name=='roomledger-$STAGE-read-meter'].stateMachineArn" --output text
aws stepfunctions list-executions --state-machine-arn $SM --max-results 5 --query "executions[].[status,startDate,stopDate]" --output table
aws logs tail /aws/lambda/roomledger-$STAGE-read-document --since 15m
aws logs tail /aws/lambda/roomledger-$STAGE-photo-ingest --since 15m
```

Each meter photo should produce one **SUCCEEDED** execution, and **read-document** logs **readable=True, confidence=...**.

#### 5.5.4 Object Lock protects the evidence

After an inspection record is locked, its photos are copied to the evidence bucket. Try to delete one:

```powershell
$EVIDENCE = "roomledger-$STAGE-evidence-$ACCOUNT_ID"
$V = aws s3api list-object-versions --bucket $EVIDENCE --max-items 1 --query "Versions[0].[Key,VersionId]" --output text
$KEY, $VER = $V -split "`t"
aws s3api delete-object --bucket $EVIDENCE --key $KEY --version-id $VER
```

Expected: **AccessDenied** because the object is protected by Object Lock. Nobody, including the administrator, can change or delete the evidence during the retention period without the special **s3:BypassGovernanceRetention** permission.

#### 5.5.5 Monitor with CloudWatch

```powershell
aws cloudwatch describe-alarms --alarm-name-prefix roomledger-$STAGE --query "MetricAlarms[].[AlarmName,StateValue]" --output table
aws cloudwatch set-alarm-state --alarm-name roomledger-$STAGE-api-5xx --state-value ALARM --state-reason "Workshop test"
```

- The **set-alarm-state** command forces one alarm into **ALARM**: the SNS topic emails the alert address (confirm the subscription first, see 5.4.1). The alarm returns to **OK** at its next evaluation.
- Open **CloudWatch → Dashboards → roomledger-<stage>** to see API requests, errors and latency, Lambda errors and throttles, RDS and the queues.
- Use **CloudWatch → Logs Insights** on **/aws/lambda/roomledger-&lt;stage&gt;-api** to search request errors.

**Issue we hit:** **roomledger-dev-rds-freeable-memory** was in **ALARM** right after the deploy. A **db.t4g.micro** instance has only 1 GB of RAM and PostgreSQL uses most of it, so the free memory (about 53 MB) stays below the 128 MB threshold. This is normal for a micro instance; lower the threshold for small instances or use **db.t4g.small**.
