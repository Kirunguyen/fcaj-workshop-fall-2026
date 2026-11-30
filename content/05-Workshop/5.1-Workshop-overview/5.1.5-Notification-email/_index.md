---
title : "Notification email flow"
date : 2026-11-29
weight : 5
chapter : false
pre : " <b> 5.1.5 </b> "
---

#### 5.1.5.1 Goal

Business events (invites, invoices, new readings) are sent to users as emails.

#### 5.1.5.2 Flow diagram

![Notification email flow](/images/5-Workshop/flows/flow-5-notification-email.png)

<div align="center"><i>Figure 5.1.5: Notification email flow</i></div>

#### 5.1.5.3 Processing steps

1. The api Lambda or meter-persist writes an event file to the **outbox** bucket (events/...).
2. S3 emits Object Created; **EventBridge** filters on the key prefix.
3. The rule invokes the **notify Lambda** (outside the VPC), which reads the event and builds the email.
4. **Amazon SES** sends the email from the verified address to the user.
5. If the Lambda call fails after 2 retries, the event goes to an **SQS DLQ**.

#### 5.1.5.4 AWS services and why

+ **Outbox pattern** - the database transaction and the email are decoupled, a failed email never breaks the transaction.
+ **SES** - very low cost; a new account is in the sandbox and needs production access (5.1).
+ **Scoped IAM** - notify can only send from the configured sender (ses:FromAddress).

#### 5.1.5.5 Where it is deployed and tested

Deployed in 5.4.4 (ai stack); SES address verified in 5.2. Tested in 5.5.3.