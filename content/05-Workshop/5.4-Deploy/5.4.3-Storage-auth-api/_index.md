---
title : "Storage, Auth and Api"
date : 2026-11-29
weight : 3
chapter : false
pre : " <b> 5.4.3 </b> "
---

#### 5.4.3.1 Deploy the stacks

```powershell
cdk deploy roomledger-$STAGE-storage roomledger-$STAGE-auth roomledger-$STAGE-api @CTX --require-approval never
```

- **storage**: 4 buckets, all with Block Public Access: **incoming** (uploads, deleted after 7 days), **outbox** (events, deleted after 7 days), **derived** (previews) and **evidence** (Object Lock).
- **auth**: two Cognito user pools: **users** (self sign-up) and **admins** (MFA required, only admins create users), plus the **post-confirmation** Lambda.
- **api**: REST API Gateway with a Cognito authorizer, in front of the **api** Lambda.

Result in our account (**dev**): storage 47 s, auth 80 s, api 69 s, exit code 0, 4.1 minutes in total. Note the **ApiUrl** output.

![Deploy storage, auth and api](/images/5-Workshop/5.4.3-storage-auth-api.png)

<div align="center"><i>Figure 5.4.3.1: Deploy storage, auth and api</i></div>

#### 5.4.3.2 Check the result

```powershell
$ACCOUNT_ID = aws sts get-caller-identity --query Account --output text
aws s3api get-object-lock-configuration --bucket roomledger-$STAGE-evidence-$ACCOUNT_ID
aws s3api get-public-access-block --bucket roomledger-$STAGE-incoming-$ACCOUNT_ID --query PublicAccessBlockConfiguration --output table
$ADMINS = aws cognito-idp list-user-pools --max-results 10 --query "UserPools[?Name=='roomledger-$STAGE-admins'].Id | [0]" --output text
aws cognito-idp describe-user-pool --user-pool-id $ADMINS --query "UserPool.{Name:Name,Mfa:MfaConfiguration,AdminCreateOnly:AdminCreateUserConfig.AllowAdminCreateUserOnly}" --output table

$API_URL = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-api --query "Stacks[0].Outputs[?OutputKey=='ApiUrl'].OutputValue" --output text
curl.exe -s -w "  HTTP %{http_code}`n" "${API_URL}api/v1/health"
curl.exe -s -o NUL -w "HTTP %{http_code}`n" "${API_URL}api/v1/tenancies"
```

| Check | Expected (our result, **dev**) |
|---|---|
| Evidence Object Lock | **Enabled**, **GOVERNANCE**, 1 day (365 days for prod) |
| Incoming Block Public Access | all four **True** |
| Admins pool | **Mfa: ON**, **AdminCreateOnly: True** |
| **GET /api/v1/health** | **{"success":true,"message":"ok"}**, HTTP 200 |
| **GET /api/v1/tenancies** without a token | HTTP 401: the Cognito authorizer blocks it |
