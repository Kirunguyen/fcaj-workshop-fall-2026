---
title : "Challenges and future work"
date : 2026-11-29
weight : 7
chapter : false
pre : " <b> 5.7. </b> "
---

#### 5.7.1 Issues we met and how we solved them

| Issue | Cause | Fix |
|---|---|---|
| Bedrock returned **ThrottlingException** on the first call | A new account has a Claude Haiku 4.5 token quota of 0 | Open an AWS Support case for a quota increase before the demo (5.1) |
| Opening meter photos were not read by the AI on AWS | The opening-photo AI reader was only wired for local runs | Route opening photos through the existing **read-meter** state machine (meter-prepare → read-document → meter-persist) |
| Tenants could not view the contract scan | Contract files stayed in the pending-upload state | The **photo-ingest** Lambda now marks contract files received on the S3 event |
| Electricity meter photos returned empty AI answers | The model output token limit was too low | Raise the output token limit |
| VPC Lambdas started slowly (7–9 s) | 512 MB of memory; CPU scales with memory | Raise memory to 1024 MB |
| The **rds-freeable-memory** alarm was always in ALARM | The default threshold is too high for **db.t4g.micro** | Lower the threshold for micro instances or use **db.t4g.small** |
| The first migration on a new database failed with **28P01** | No IAM users existed in PostgreSQL yet | Send the RDS master password once (**BootstrapPassword**) to create the IAM users |
| **cdk destroy** ended in **DELETE_FAILED** for the edge and storage stacks | Versioned buckets still had objects | Empty the buckets before destroying the stacks (5.6) |

#### 5.7.2 Lessons learned

+ **Check quotas early** - the default quota of a new service (Bedrock) can be 0, and AWS Support takes a few days.
+ **Local is not AWS** - a feature that works locally must be tested again on AWS, especially the parts wired by events.
+ **Clean-up needs a script too** - versioned buckets and RETAIN resources must be deleted separately, or they keep costing money.

#### 5.7.3 Future work

+ **Bank transfer reconciliation** - match bank transactions to invoices automatically.
+ **Itemised move-out deductions** - record each deduction and export a settlement PDF.
+ **Zalo notifications** - send invoices and payment reminders through Zalo as well as email.
+ **Mobile app** - take meter photos and pay directly from a phone.
