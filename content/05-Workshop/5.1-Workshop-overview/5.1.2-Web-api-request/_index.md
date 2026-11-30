---
title : "Web app and API request flow"
date : 2026-11-29
weight : 2
chapter : false
pre : " <b> 5.1.2 </b> "
---

#### 5.1.2.1 Goal

A user opens the web app, signs in and calls the API securely.

#### 5.1.2.2 Flow diagram

![Web app and API request flow](/images/5-Workshop/flows/flow-2-web-api-request.png)

<div align="center"><i>Figure 5.1.2: Web app and API request flow</i></div>

#### 5.1.2.3 Processing steps

1. The browser loads the Angular web app from **Amazon CloudFront**; CloudFront reads the web bucket through **Origin Access Control**, the bucket is not public.
2. The user signs in with **Amazon Cognito** and gets a JWT.
3. API calls carry the JWT through **AWS WAF** (managed rules, rate limit) to **Amazon API Gateway**; the Cognito authorizer checks the token.
4. API Gateway invokes the **api Lambda** in a private subnet; the Lambda reads and writes RDS with an IAM token.

#### 5.1.2.4 AWS services and why

+ **CloudFront + S3** - static web with cache and HTTPS at low cost.
+ **WAF** - blocks malicious and abusive requests before they reach Lambda.
+ **VPC without NAT** - Lambdas only leave through VPC endpoints, lowering cost and attack surface.

#### 5.1.2.5 Where it is deployed and tested

Deployed in 5.4.3 (api stack) and 5.4.5 (edge stack). Tested in 5.5.1.