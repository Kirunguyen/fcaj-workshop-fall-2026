---
title: "4.5.4 Deploy Storage, Auth, and API"
weight: 5
---

This section deploys the S3 buckets, Cognito user pools, API Gateway, and the API Lambda.

Deploy the stacks
Run from your terminal:

bash
cdk deploy roomledger-prod-storage roomledger-prod-auth roomledger-prod-api $CTX
Verify S3 Buckets (Console)
In the AWS Console search bar, type S3 and select it.

You will see four buckets named roomledger-prod-incoming-{account-id}, -outbox-, -derived-, and -evidence-.

Click on the evidence bucket. Go to the Properties tab.

Scroll down to Object Lock and verify it is Enabled with a default retention of GOVERNANCE for 365 days.

Go to the Permissions tab for all four buckets and verify Block all public access is set to On.

Verify Cognito (Console)
In the AWS Console search bar, type Cognito and select it.

Click on the roomledger-prod-admins user pool.

Go to the Sign-in experience tab and verify Multi-factor authentication (MFA) is set to Required (or On).

Go to the Sign-up tab and verify Self-service sign-up is disabled (Admin-only creation).

[!NOTE]
Retrieving values for the Frontend: We need USERS_POOL, USERS_CLIENT, and API_URL for later chapters.

You can find USERS_POOL under Cognito > User pools.

You can find USERS_CLIENT under Cognito > User pools > roomledger-prod-users > App integration > App clients.

You can find API_URL under API Gateway > APIs > roomledger-prod-api > Stages > prod.
