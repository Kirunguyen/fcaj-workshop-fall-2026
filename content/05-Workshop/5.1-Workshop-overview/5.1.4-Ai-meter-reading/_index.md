---
title : "AI meter reading flow"
date : 2026-11-29
weight : 4
chapter : false
pre : " <b> 5.1.4 </b> "
---

#### 5.1.4.1 Goal

Electricity and water meter photos are read by AI into a value the landlord approves, instead of typing it.

#### 5.1.4.2 Flow diagram

![AI meter reading flow](/images/5-Workshop/flows/flow-4-ai-meter-reading.png)

<div align="center"><i>Figure 5.1.4: AI meter reading flow</i></div>

#### 5.1.4.3 Processing steps

1. The landlord uploads a meter photo to the **incoming** bucket.
2. EventBridge catches the Object Created event and starts the **AWS Step Functions** read-meter state machine.
3. **meter-prepare** (inside the VPC) finds the photo row in RDS.
4. **read-document** (outside the VPC) reads the prompt and model id from **SSM Parameter Store** and calls **Amazon Bedrock** (Claude Haiku 4.5) to read the value.
5. **meter-persist** (inside the VPC) saves the result to RDS for the landlord to approve; unreadable photos go to manual review.
6. If the start fails after 2 retries, the event goes to an **SQS DLQ** with an alarm.

#### 5.1.4.4 AWS services and why

+ **Step Functions** - each step has its own retry and error branch, easy to follow in the console.
+ **Bedrock** - managed model, pay per token, nothing to host.
+ **Inside/outside VPC split** - only the Lambda that calls Bedrock runs outside the VPC; Lambdas that touch the database stay in private subnets.

#### 5.1.4.5 Where it is deployed and tested

Deployed in 5.4.4 (ai stack). Tested in 5.5.3.