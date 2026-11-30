---
title : "Observability, Workflow và AI"
date : 2026-11-29
weight : 4
chapter : false
pre : " <b> 5.4.4 </b> "
---

#### 5.4.4.1 Deploy các stack

```powershell
cdk deploy roomledger-$STAGE-observability roomledger-$STAGE-workflow roomledger-$STAGE-ai @CTX --require-approval never
```

- **observability**: SNS topic **roomledger-&lt;stage&gt;-alarms** (email), CloudWatch dashboard và các alarm cho lỗi và độ trễ API, lỗi và throttle Lambda, RDS và hàng đợi.
- **workflow**: các rule EventBridge, hàng đợi SQS cho ảnh kèm dead-letter queue, và các Lambda xử lý ảnh (**photo-ingest**, **photo-derive**, **evidence-seal**).
- **ai**: state machine Step Functions **roomledger-&lt;stage&gt;-read-meter** (**meter-prepare** → **read-document** gọi Amazon Bedrock → **meter-persist**), dead-letter queue của nó, và Lambda **notify** gửi email qua SES.

Kết quả trên tài khoản nhóm (**dev**): observability 15 giây, workflow 151 giây, ai 179 giây, mã thoát 0, tổng 6,5 phút.

![Deploy observability, workflow và ai](/images/5-Workshop/5.4.4-deploy.png)

<div align="center"><i>Hình 5.4.4.1: Deploy observability, workflow và ai</i></div>

#### 5.4.4.2 Kiểm tra kết quả

```powershell
aws cloudwatch describe-alarms --alarm-name-prefix roomledger-$STAGE --query "MetricAlarms[].[AlarmName,StateValue]" --output table
aws events list-rules --name-prefix roomledger-$STAGE --query "Rules[].[Name,State]" --output table
aws stepfunctions list-state-machines --query "stateMachines[?starts_with(name,'roomledger-$STAGE')].[name,type]" --output table
aws sqs list-queues --queue-name-prefix roomledger-$STAGE --query QueueUrls --output table
```

Kết quả nhóm (**dev**): 16 alarm, 5 rule EventBridge đều **ENABLED**, state machine **roomledger-dev-read-meter**, và 3 hàng đợi (**photo-queue**, **workflow-dlq**, **ai-dlq**).

Xác nhận email **AWS Notification - Subscription Confirmation** của topic alarm, nếu không sẽ không nhận được email cảnh báo nào.

**Lỗi nhóm gặp:** ngay sau khi deploy, alarm **roomledger-dev-rds-freeable-memory** ở trạng thái **ALARM**. Ngưỡng của nó là bộ nhớ trống dưới 128 MB, nhưng **db.t4g.micro** chỉ có 1 GB RAM và PostgreSQL dùng gần hết, nên bộ nhớ trống đo được khoảng 53 MB. Đây là đặc điểm bình thường của instance micro, không phải sự cố. Hạ ngưỡng cho instance nhỏ (ví dụ 32–64 MB) hoặc dùng **db.t4g.small**.

Các stack ứng dụng đã deploy xong. Tiếp tục kiểm thử ở 5.5.
