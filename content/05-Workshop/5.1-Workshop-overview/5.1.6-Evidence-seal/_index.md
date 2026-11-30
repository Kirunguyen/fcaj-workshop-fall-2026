---
title : "Inspection lock and evidence seal flow"
date : 2026-11-29
weight : 6
chapter : false
pre : " <b> 5.1.6 </b> "
---

#### 5.1.6.1 Goal

When a move-in inspection is locked, its photos are sealed so nobody can change or delete them; they serve as evidence at move-out.

#### 5.1.6.2 Flow diagram

![Inspection lock and evidence seal flow](/images/5-Workshop/flows/flow-6-evidence-seal.png)

<div align="center"><i>Figure 5.1.6: Inspection lock and evidence seal flow</i></div>

#### 5.1.6.3 Processing steps

1. The landlord locks the inspection through the API; the api Lambda writes an InspectionLocked event to the **outbox** bucket.
2. **EventBridge** invokes the **evidence-seal Lambda**.
3. The Lambda checks the SHA-256 of the original photo in the incoming bucket, copies it to the **evidence** bucket (S3 Object Lock GOVERNANCE, encrypted with **AWS KMS**) and checks the SHA-256 again.
4. The Lambda saves the SEALED status and version id in RDS; a photo with a wrong hash is not copied and an audit row is written.
5. **AWS CloudTrail** records data events on the evidence bucket; **Amazon GuardDuty** watches for unusual S3 access.

#### 5.1.6.4 AWS services and why

+ **S3 Object Lock** - write once, cannot be deleted during retention, which is what evidence needs.
+ **KMS** - a dedicated key for the evidence bucket, with auditable key usage.
+ **CloudTrail + GuardDuty** - shows who read or tried to delete the evidence.

#### 5.1.6.5 Where it is deployed and tested

Deployed in 5.4.1 (security stack), 5.4.3 (storage stack) and 5.4.4 (workflow stack). Tested in 5.5.4.