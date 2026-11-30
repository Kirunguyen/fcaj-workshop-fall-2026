---
title : "Deployment and database migration flow"
date : 2026-11-29
weight : 8
chapter : false
pre : " <b> 5.1.8 </b> "
---

#### 5.1.8.1 Goal

Infrastructure is deployed from code without long-lived access keys, and the database schema is updated safely.

#### 5.1.8.2 Flow diagram

![Deployment and database migration flow](/images/5-Workshop/flows/flow-8-deploy-cicd.png)

<div align="center"><i>Figure 5.1.8: Deployment and database migration flow</i></div>

#### 5.1.8.3 Processing steps

1. A developer pushes code (or runs cdk deploy locally).
2. **GitHub Actions** gets an OIDC token and calls AssumeRoleWithWebIdentity on an **IAM role** that only trusts this repository and branch.
3. **AWS CDK** synthesises and **AWS CloudFormation** deploys the 10 stacks.
4. After the deploy, the **migrate Lambda** is invoked with migrate.sql and applies the idempotent EF Core migrations to RDS.
5. Only on the first run against a new database, the master password from **Secrets Manager** is passed once to create the IAM users.

#### 5.1.8.4 AWS services and why

+ **IaC with CDK (C#)** - reproducible, reviewable, 161 infrastructure unit tests.
+ **OIDC** - no access keys stored in GitHub.
+ **Idempotent migrations** - safe to run again.

#### 5.1.8.5 Where it is deployed and tested

Prepared in 5.3.2 (CDK bootstrap, GitHub OIDC); migration in 5.4.2.