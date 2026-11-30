---
title : "Monitoring, alarms and budget flow"
date : 2026-11-29
weight : 7
chapter : false
pre : " <b> 5.1.7 </b> "
---

#### 5.1.7.1 Goal

The team gets an email as soon as the system fails, slows down or goes over budget.

#### 5.1.7.2 Flow diagram

![Monitoring, alarms and budget flow](/images/5-Workshop/flows/flow-7-monitoring-alarms.png)

<div align="center"><i>Figure 5.1.7: Monitoring, alarms and budget flow</i></div>

#### 5.1.7.3 Processing steps

1. Lambda, API Gateway, the SQS DLQs and RDS send metrics to **Amazon CloudWatch**.
2. 16 **CloudWatch alarms** (API errors and latency, Lambda errors and throttles, RDS, queue age, DLQs) and a dashboard watch these metrics.
3. When an alarm goes to ALARM it notifies the **SNS alarm topic**, which emails the team.
4. **AWS Budgets** compares the monthly cost with the limit and notifies the **SNS budget topic** when it is exceeded.

#### 5.1.7.4 AWS services and why

+ **CloudWatch** - metrics from every service out of the box, no agent to install.
+ **SNS** - one topic, many subscribers, easy to add more channels.
+ **Budgets** - catches forgotten resources early.

#### 5.1.7.5 Where it is deployed and tested

Deployed in 5.4.1 (security stack: Budgets) and 5.4.4 (observability stack). Tested in 5.5.5.