---
title : "Photo upload flow"
date : 2026-11-29
weight : 3
chapter : false
pre : " <b> 5.1.3 </b> "
---

#### 5.1.3.1 Goal

Photos (move-in inspection, contract, meters) go straight to S3 and are processed asynchronously.

#### 5.1.3.2 Flow diagram

![Photo upload flow](/images/5-Workshop/flows/flow-3-photo-upload.png)

<div align="center"><i>Figure 5.1.3: Photo upload flow</i></div>

#### 5.1.3.3 Processing steps

1. The web app asks the API for a **presigned URL**; the api Lambda returns a short-lived URL.
2. The browser PUTs the photo straight into the **incoming** bucket, without going through Lambda.
3. S3 sends an Object Created event to **Amazon EventBridge**; a rule invokes the **photo-ingest Lambda**, which records the photo in RDS.
4. photo-ingest writes a PhotoReceived event to the **outbox** bucket; EventBridge routes it to the **SQS photo queue**.
5. The **photo-derive Lambda** reads the queue and writes a thumbnail to the **derived** bucket.

#### 5.1.3.4 AWS services and why

+ **Presigned URL** - large files skip API Gateway (10 MB limit) and use no Lambda time.
+ **Outbox bucket** - VPC Lambdas publish events through the free S3 Gateway endpoint, no EventBridge endpoint needed.
+ **SQS + DLQ** - smooths load, retries automatically, failures are not lost.

#### 5.1.3.5 Where it is deployed and tested

Deployed in 5.4.3 (storage stack) and 5.4.4 (workflow stack). Tested in 5.5.3.