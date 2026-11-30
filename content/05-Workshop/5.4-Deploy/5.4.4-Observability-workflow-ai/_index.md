---
title : "Observability, Workflow and AI"
date : 2026-11-29
weight : 4
chapter : false
pre : " <b> 5.4.4 </b> "
---

#### 5.4.4.1 Deploy the stacks

```powershell
cdk deploy roomledger-$STAGE-observability roomledger-$STAGE-workflow roomledger-$STAGE-ai @CTX --require-approval never
```

- **observability**: SNS topic **roomledger-&lt;stage&gt;-alarms** (email), CloudWatch dashboard and alarms for API errors and latency, Lambda errors and throttles, RDS and the queues.
- **workflow**: EventBridge rules, the SQS photo queue with a dead-letter queue, and the photo Lambdas (**photo-ingest**, **photo-derive**, **evidence-seal**).
- **ai**: Step Functions state machine **roomledger-&lt;stage&gt;-read-meter** (**meter-prepare** → **read-document**, which calls Amazon Bedrock → **meter-persist**), its dead-letter queue, and the **notify** Lambda that sends emails through SES.

Result in our account (**dev**): observability 15 s, workflow 151 s, ai 179 s, exit code 0, 6.5 minutes in total.

![Deploy observability, workflow and ai](/images/5-Workshop/5.4.4-deploy.png)

<div align="center"><i>Figure 5.4.4.1: Deploy observability, workflow and ai</i></div>

#### 5.4.4.2 Check the result

```powershell
aws cloudwatch describe-alarms --alarm-name-prefix roomledger-$STAGE --query "MetricAlarms[].[AlarmName,StateValue]" --output table
aws events list-rules --name-prefix roomledger-$STAGE --query "Rules[].[Name,State]" --output table
aws stepfunctions list-state-machines --query "stateMachines[?starts_with(name,'roomledger-$STAGE')].[name,type]" --output table
aws sqs list-queues --queue-name-prefix roomledger-$STAGE --query QueueUrls --output table
```

Our result (**dev**): 16 alarms, 5 EventBridge rules all **ENABLED**, the state machine **roomledger-dev-read-meter**, and 3 queues (**photo-queue**, **workflow-dlq**, **ai-dlq**).

Confirm the **AWS Notification - Subscription Confirmation** email for the alarm topic, otherwise no alarm email is delivered.

**Issue we hit:** right after the deploy, **roomledger-dev-rds-freeable-memory** was in **ALARM**. Its threshold is less than 128 MB of free memory, but **db.t4g.micro** has only 1 GB of RAM and PostgreSQL uses most of it, so the free memory we measured was about 53 MB. This is normal for a micro instance, not a failure. Lower the threshold for small instances (for example 32–64 MB) or use **db.t4g.small**.

The application stacks are now deployed. Continue with testing in 5.5.
