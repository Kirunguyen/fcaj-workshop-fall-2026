---
title : "Storage, Auth và Api"
date : 2026-11-29
weight : 3
chapter : false
pre : " <b> 5.4.3 </b> "
---

#### 5.4.3.1 Deploy các stack

```powershell
cdk deploy roomledger-$STAGE-storage roomledger-$STAGE-auth roomledger-$STAGE-api @CTX --require-approval never
```

- **storage**: 4 bucket, tất cả bật Block Public Access: **incoming** (ảnh tải lên, tự xoá sau 7 ngày), **outbox** (sự kiện, tự xoá sau 7 ngày), **derived** (ảnh xem trước) và **evidence** (Object Lock).
- **auth**: hai Cognito user pool: **users** (tự đăng ký) và **admins** (bắt buộc MFA, chỉ admin tạo user), kèm Lambda **post-confirmation**.
- **api**: REST API Gateway có Cognito authorizer, đứng trước Lambda **api**.

Kết quả trên tài khoản nhóm (**dev**): storage 47 giây, auth 80 giây, api 69 giây, mã thoát 0, tổng 4,1 phút. Ghi lại output **ApiUrl**.

![Deploy storage, auth và api](/images/5-Workshop/5.4.3-storage-auth-api.png)

<div align="center"><i>Hình 5.4.3.1: Deploy storage, auth và api</i></div>

#### 5.4.3.2 Kiểm tra kết quả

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

| Kiểm tra | Mong đợi (kết quả nhóm, **dev**) |
|---|---|
| Object Lock bucket evidence | **Enabled**, **GOVERNANCE**, 1 ngày (prod 365 ngày) |
| Block Public Access bucket incoming | cả bốn mục **True** |
| Pool admins | **Mfa: ON**, **AdminCreateOnly: True** |
| **GET /api/v1/health** | **{"success":true,"message":"ok"}**, HTTP 200 |
| **GET /api/v1/tenancies** không có token | HTTP 401: Cognito authorizer chặn lại |
