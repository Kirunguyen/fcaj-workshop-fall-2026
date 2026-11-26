---
title: "4.5.5 Deploy Observability and Workflow"
weight: 5
---

This section deploys the CloudWatch alarms, EventBridge rules, SQS queues, and the background processing Lambdas.

Deploy the stacks
Run from your terminal:

bash
cdk deploy roomledger-prod-observability roomledger-prod-workflow $CTX
Subscribe to Alarms (Console)
In the AWS Console search bar, type SNS and select it.

In the left navigation pane, choose Topics.

Click on roomledger-prod-alarms.

Click Create subscription.

Configure the subscription:

Protocol: Email

Endpoint: <your email address>

Click Create subscription.

Check your email inbox for a message from AWS Notifications and click Confirm subscription.

Verify Event Flow (Console)
In the AWS Console search bar, type EventBridge and select it.

In the left navigation pane, choose Rules.

Verify there are 4 rules prefixed with roomledger-prod-workflow and that they are in the ENABLED state.

In the AWS Console search bar, type SQS and select it.

Verify the presence of roomledger-prod-photo-queue and roomledger-prod-workflow-dlq.

Verify CloudWatch Alarms (Console)
In the AWS Console search bar, type CloudWatch and select it.

In the left navigation pane, choose Alarms > All alarms.

Verify you have 4 alarms (api-5xx, lambda-throttles, rds-free-storage, and workflow-dlq-not-empty) and that their state is OK.
