---
title: "4.5 Test and monitor"
weight: 5
---

#### What you will test

This section checks that the production infrastructure works as designed, using **cURL** and the **AWS CLI**, without the frontend:

- API Gateway responds, and the API Lambda in the VPC connects to RDS with an IAM token.
- Protected endpoints reject requests without a Cognito token.
- Cognito sign-up triggers the `post-confirmation` Lambda (a VPC Lambda calling Cognito through the Interface endpoint).
- The web app and the API respond through the CloudFront domain.
- A new object in the incoming bucket goes through EventBridge to the `photo-ingest` Lambda and to the `read-meter` state machine.
- S3 Object Lock blocks deleting evidence.
- CloudWatch alarms send email through SNS.

#### Content

- [5.5.1 Test the API and data flows](#551-test-the-api-and-data-flows)
- [5.5.2 Monitor with CloudWatch](#552-monitor-with-cloudwatch)

### 5.5.1 Test the API and data flows

The commands use `API_URL`, `USERS_POOL`, `USERS_CLIENT`, `INCOMING` and `EVIDENCE` from 5.4.3. `API_URL` ends with `/`. The same API is also reachable at `$WEB_URL/api/v1/...` through CloudFront (5.4.5).

#### Call the API

1. The health endpoint needs no token:

```bash
curl -s ${API_URL}api/v1/health
```

- Expected: `{"success":true,"message":"ok"}`. The first call can take a few seconds while the .NET Lambda starts.

2. Call a protected endpoint without a token:

```bash
curl -s -o /dev/null -w "%{http_code}\n" ${API_URL}api/v1/properties
```

- Expected: `401`. The API Gateway Cognito authorizer blocks the request before it reaches the Lambda.

3. Call an invite link that does not exist (goes through the API Lambda and RDS):

```bash
curl -s -w "\n%{http_code}\n" ${API_URL}api/v1/invites/does-not-exist
```

- Expected: status `410` with `errorCode` `INVITE_INVALID`. This shows the API Lambda read the database with IAM authentication.
- If you get `500` or `502`, check the logs in 5.5.2; usually the migration (5.4.2) has not been run.

![api tests](/images/5-Workshop/5.5-Test-monitor/api-tests.png)

#### Sign up a Cognito user

1. Sign up a test landlord with your real email. Replace `<PASSWORD>` with a password of your own that meets the user pool policy (at least 8 characters, with upper case, lower case, a digit and a symbol), and do not write it into any document or repository:

```bash
export TEST_EMAIL=<your email>
aws cognito-idp sign-up --client-id $USERS_CLIENT \
  --username $TEST_EMAIL --password '<PASSWORD>' \
  --user-attributes Name=email,Value=$TEST_EMAIL Name=name,Value="Test Landlord"
```

2. Confirm the account as an administrator (instead of the emailed code):

```bash
aws cognito-idp admin-confirm-sign-up --user-pool-id $USERS_POOL --username $TEST_EMAIL
```

3. Check that the user was added to the `landlord` group (sign-up without an invite link makes a landlord):

```bash
aws cognito-idp admin-list-groups-for-user --user-pool-id $USERS_POOL --username $TEST_EMAIL \
  --query "Groups[].GroupName"
```

4. Read the `post-confirmation` log. It must contain `PostConfirmation role=Landlord`:

```bash
aws logs tail /aws/lambda/roomledger-prod-post-confirmation --since 10m
```

- This Lambda runs inside the VPC: it calls Cognito through the `cognito-idp` Interface endpoint and writes the `app_user` table in RDS.

#### Photo flow: S3 → EventBridge → Lambda

1. Upload a test file to the incoming bucket:

```bash
echo "ping" > ping.txt
aws s3 cp ping.txt s3://$INCOMING/test/ping.txt
```

2. After about 30 seconds, read the `photo-ingest` log:

```bash
aws logs tail /aws/lambda/roomledger-prod-photo-ingest --since 5m
```

- Expected: a line `Bỏ qua object không có bản ghi photo: test/ping.txt` (object skipped, no photo record). The file belongs to no record so it is skipped, but the log shows the "Object Created" event went through EventBridge to the Lambda. The file is deleted after 7 days by the lifecycle rule.

3. The same upload also starts the `read-meter` state machine. Because the file is not a meter photo, `meter-prepare` finds no reading waiting for AI and the execution ends at the `Ignore` state:

```bash
aws stepfunctions list-executions \
  --state-machine-arn arn:aws:states:$AWS_REGION:$ACCOUNT_ID:stateMachine:roomledger-prod-read-meter \
  --max-results 3 --query "executions[].[name,status]" --output table
```

- Expected: a recent execution with status `SUCCEEDED`. A real meter photo goes on to `read-document` (Bedrock) and `meter-persist`.

#### Object Lock blocks deleting evidence

1. Write a test object to the evidence bucket and get its version:

```bash
echo "evidence" > k3.txt
export VID=$(aws s3api put-object --bucket $EVIDENCE --key test/k3.txt --body k3.txt --query VersionId --output text)
aws s3api get-object-retention --bucket $EVIDENCE --key test/k3.txt --version-id $VID
```

- The object gets the default `GOVERNANCE` retention of 365 days.

2. Try to delete that version:

```bash
aws s3api delete-object --bucket $EVIDENCE --key test/k3.txt --version-id $VID
```

- Expected: **AccessDenied**, the object is protected by Object Lock. Only a principal with `s3:BypassGovernanceRetention` that sends the bypass flag can delete it; the clean-up in 5.6 uses this.

![object lock test](/images/5-Workshop/5.5-Test-monitor/object-lock-denied.png)

#### Section summary

You tested API Gateway and CloudFront, the Cognito authorizer, VPC Lambdas calling RDS and Cognito through endpoints, the S3 → EventBridge → Lambda and Step Functions event flow, and Object Lock on the evidence bucket.

### 5.5.2 Monitor with CloudWatch

#### Dashboard

1. Open the **CloudWatch console** → **Dashboards** → **roomledger-prod**.
2. The dashboard shows:
   - API: 4xx / 5xx errors and latency (average, p90).
   - Lambda: errors and throttles per function (`api`, `post-confirmation`, `migrate`, `photo-ingest`, `photo-derive`, `evidence-seal`, `read-document`, `meter-prepare`, `meter-persist`, `notify`).
   - RDS: CPU, connections, free storage.
   - DLQ: undeliverable events in `workflow-dlq`.
3. After the tests in 5.5.1, the API chart shows 4xx (401 and 410) and the RDS chart shows connections.

![dashboard](/images/5-Workshop/5.5-Test-monitor/dashboard.png)

#### Logs

1. Read the latest log lines of each Lambda:

```bash
for f in api post-confirmation migrate photo-ingest; do
  echo "== $f"; aws logs tail /aws/lambda/roomledger-prod-$f --since 30m | tail -5
done
```

- Logs of the Workflow and Ai Lambdas (`photo-ingest`, `photo-derive`, `evidence-seal`, `read-document`, `meter-prepare`, `meter-persist`, `notify`) and of the `read-meter` state machine are kept for 90 days.

2. Search for errors in the API Lambda log:

```bash
aws logs filter-log-events --log-group-name /aws/lambda/roomledger-prod-api \
  --filter-pattern "ERROR" --start-time $(( ($(date +%s) - 3600) * 1000 )) \
  --query "events[].message" --output text
```

#### Test an alarm

1. Set the API 5xx alarm to ALARM to test the email path:

```bash
aws cloudwatch set-alarm-state --alarm-name roomledger-prod-api-5xx \
  --state-value ALARM --state-reason "Workshop test"
```

2. After about a minute, the email subscribed in 5.4.4 receives **ALARM: "roomledger-prod-api-5xx"**.
3. The alarm goes back to `OK` at the next evaluation (5 minutes) because there are no real 5xx errors.

![alarm email](/images/5-Workshop/5.5-Test-monitor/alarm-email.png)

- The 16 alarms (all prefixed `roomledger-prod-`, all sending to the `roomledger-prod-alarms` topic). Thirteen come from the observability stack:
  - `api-5xx` - API Gateway returns 5XX 5 or more times in 5 minutes.
  - `api-latency-p90` - API p90 latency is 5 seconds or more over 5 minutes.
  - `lambda-throttles` - any Lambda in the account is throttled.
  - `rds-free-storage` - RDS has less than 2 GB free storage.
  - `rds-cpu` - RDS CPU is 80% or more over 5 minutes.
  - `rds-connections` - RDS has 60 or more connections at the same time.
  - `rds-freeable-memory` - RDS has less than 128 MB freeable memory.
  - `photo-queue-age` - the oldest message in `photo-queue` has waited 5 minutes or more.
  - `api-errors`, `post-confirmation-errors`, `photo-ingest-errors`, `photo-derive-errors`, `evidence-seal-errors` - the Lambda reports 1 or more errors in 5 minutes (`migrate` runs by hand and has no alarm).
- One comes from the workflow stack:
  - `workflow-dlq-not-empty` - the Workflow DLQ has at least 1 event.
- Two come from the ai stack:
  - `ai-dlq-not-empty` - the AI DLQ has at least 1 event (the state machine or `notify` could not be reached).
  - `read-meter-failed` - a `read-meter` execution failed, so a reading may be stuck in `PENDING_AI`.

#### Section summary

Sixteen alarms and one dashboard: the dashboard fits in the CloudWatch free tier (3 dashboards), but the free tier only covers 10 alarms, so the other 6 alarms are billed. You checked the dashboard, read and searched Lambda logs, and confirmed that alarms reach your email through SNS.
