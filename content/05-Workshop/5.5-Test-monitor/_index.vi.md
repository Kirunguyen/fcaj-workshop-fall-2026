---
title : "Kiểm thử và giám sát"
date : 2026-11-29
weight : 5
chapter : false
pre : " <b> 5.5. </b> "
---

Dùng các biến của 5.4 (**$STAGE**, **$env:AWS_REGION**) trong cùng cửa sổ PowerShell.

```powershell
$ACCOUNT_ID = aws sts get-caller-identity --query Account --output text
$WEB_URL = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-edge --query "Stacks[0].Outputs[?OutputKey=='WebUrl'].OutputValue" --output text
```

#### 5.5.1 API và phân quyền

```powershell
curl.exe -s -w "  HTTP %{http_code}`n" "$WEB_URL/api/v1/health"
curl.exe -s -o NUL -w "HTTP %{http_code}`n" "$WEB_URL/api/v1/tenancies"
```

| Yêu cầu | Mong đợi |
|---|---|
| **GET /api/v1/health** | **{"success":true,"message":"ok"}**, HTTP 200 |
| **GET /api/v1/tenancies** không có token | HTTP 401: Cognito authorizer từ chối |

#### 5.5.2 Đăng ký bằng Cognito

1. Mở **$WEB_URL**, chọn **Đăng ký** và tạo tài khoản chủ trọ. Cognito gửi mã xác minh qua email; nhập mã để xác nhận.
2. Kiểm tra user đã có và đã xác nhận:

```powershell
$POOL = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-auth --query "Stacks[0].Outputs[?OutputKey=='UsersPoolId'].OutputValue" --output text
aws cognito-idp list-users --user-pool-id $POOL --query "Users[].[Username,UserStatus]" --output table
```

Lời gọi API đầu tiên sau khi đăng nhập sẽ tạo hồ sơ người dùng trong RDS (Lambda **post-confirmation** cũng thêm user vào đúng group).

**Ghi chú:** Khi tài khoản còn trong **SES sandbox**, email (lời mời, hoá đơn) chỉ tới được các địa chỉ đã xác minh trong SES. Xác minh trước các email thử bằng **aws sesv2 create-email-identity --email-identity &lt;email&gt;** rồi bấm link trong từng hộp thư, hoặc xin production access (xem 5.1).

#### 5.5.3 Chạy trọn luồng trên web app

Với chủ trọ: tạo nhà trọ và phòng, tạo hợp đồng có tiền cọc và tải bản scan, chụp hai ảnh đồng hồ ban đầu (AI điền sẵn số), mời người thuê. Với người thuê: nhận lời mời, kiểm tra hợp đồng và chỉ số ban đầu, chuyển khoản tiền cọc và tải ảnh chuyển khoản. Với chủ trọ: đánh dấu hoá đơn tiền cọc đã thanh toán; hợp đồng chuyển sang đang hiệu lực.

Theo dõi luồng ảnh trên AWS trong lúc làm:

```powershell
$SM = aws stepfunctions list-state-machines --query "stateMachines[?name=='roomledger-$STAGE-read-meter'].stateMachineArn" --output text
aws stepfunctions list-executions --state-machine-arn $SM --max-results 5 --query "executions[].[status,startDate,stopDate]" --output table
aws logs tail /aws/lambda/roomledger-$STAGE-read-document --since 15m
aws logs tail /aws/lambda/roomledger-$STAGE-photo-ingest --since 15m
```

Mỗi ảnh đồng hồ tạo một lần chạy **SUCCEEDED**, và **read-document** ghi log **readable=True, confidence=...**.

#### 5.5.4 Object Lock bảo vệ bằng chứng

Sau khi biên bản được khoá, ảnh được chép sang bucket evidence. Thử xoá một ảnh:

```powershell
$EVIDENCE = "roomledger-$STAGE-evidence-$ACCOUNT_ID"
$V = aws s3api list-object-versions --bucket $EVIDENCE --max-items 1 --query "Versions[0].[Key,VersionId]" --output text
$KEY, $VER = $V -split "`t"
aws s3api delete-object --bucket $EVIDENCE --key $KEY --version-id $VER
```

Kết quả mong đợi: **AccessDenied** vì object được Object Lock bảo vệ. Không ai, kể cả quản trị viên, sửa hay xoá được bằng chứng trong thời gian lưu giữ nếu không có quyền đặc biệt **s3:BypassGovernanceRetention**.

#### 5.5.5 Giám sát bằng CloudWatch

```powershell
aws cloudwatch describe-alarms --alarm-name-prefix roomledger-$STAGE --query "MetricAlarms[].[AlarmName,StateValue]" --output table
aws cloudwatch set-alarm-state --alarm-name roomledger-$STAGE-api-5xx --state-value ALARM --state-reason "Workshop test"
```

- Lệnh **set-alarm-state** ép một alarm sang **ALARM**: SNS topic gửi email tới địa chỉ nhận cảnh báo (phải xác nhận subscription trước, xem 5.4.1). Alarm tự về **OK** ở lần đánh giá kế tiếp.
- Mở **CloudWatch → Dashboards → roomledger-<stage>** để xem số request, lỗi và độ trễ API, lỗi và throttle Lambda, RDS và hàng đợi.
- Dùng **CloudWatch → Logs Insights** trên **/aws/lambda/roomledger-&lt;stage&gt;-api** để tìm lỗi request.

**Lỗi nhóm gặp:** alarm **roomledger-dev-rds-freeable-memory** ở trạng thái **ALARM** ngay sau khi deploy. **db.t4g.micro** chỉ có 1 GB RAM và PostgreSQL dùng gần hết, nên bộ nhớ trống (khoảng 53 MB) luôn dưới ngưỡng 128 MB. Đây là đặc điểm bình thường của instance micro; hạ ngưỡng cho instance nhỏ hoặc dùng **db.t4g.small**.
