---
title : "Sign-up flow"
date : 2026-11-29
weight : 1
chapter : false
pre : " <b> 5.1.1 </b> "
---

#### 5.1.1.1 Goal

A new user (landlord or tenant) creates an account and immediately gets an account row in the database.

#### 5.1.1.2 Flow diagram

![Sign-up flow](/images/5-Workshop/flows/flow-1-sign-up.png)

<div align="center"><i>Figure 5.1.1: Sign-up flow</i></div>

#### 5.1.1.3 Processing steps

1. The user signs up with an email in the web app; **Amazon Cognito** (users pool) sends a confirmation code.
2. After the email is confirmed, Cognito calls the **post-confirmation Lambda** trigger.
3. The Lambda runs in a private subnet, signs in to **Amazon RDS for PostgreSQL** with RDS IAM authentication and creates the account row.

#### 5.1.1.4 AWS services and why

+ **Amazon Cognito** - managed user directory, no passwords stored by us; the admins pool requires MFA.
+ **AWS Lambda** - runs only when someone signs up, no idle cost.
+ **RDS IAM authentication** - no database password in the code.

#### 5.1.1.5 Where it is deployed and tested

Deployed in 5.4.3 (auth stack). Tested in 5.5.2.