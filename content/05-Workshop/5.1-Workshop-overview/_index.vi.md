---
title : "Giới thiệu"
date : 2026-11-29
weight : 1
chapter : false
pre : " <b> 5.1. </b> "
---

#### Kiến trúc RoomLedger

![Kiến trúc RoomLedger](/images/5-Workshop/RoomLedger-architecture.png)

<div align="center"><i>Hình 5.1: Kiến trúc RoomLedger</i></div>

Người dùng mở web app Angular qua **Amazon CloudFront** và đăng nhập bằng **Amazon Cognito**. Lời gọi API đi qua **Amazon API Gateway** (có AWS WAF) tới **Lambda api** (.NET 8) chạy trong private subnet của **Amazon VPC**. Lambda api đọc ghi **Amazon RDS for PostgreSQL** bằng RDS IAM authentication. Để phát sự kiện, nó ghi vào bucket **outbox** qua S3 Gateway endpoint, rồi bucket outbox chuyển sự kiện tới **Amazon EventBridge**, nên VPC không cần endpoint EventBridge.

Ảnh được tải thẳng từ trình duyệt lên bucket **incoming** bằng presigned URL. Sự kiện "Object Created" của S3 đi qua EventBridge tới:

- Lambda **photo-ingest**, rồi qua hàng đợi **Amazon SQS** tới Lambda **photo-derive** (ảnh biên bản), và Lambda **evidence-seal** chép ảnh đã khoá sang bucket **evidence** có S3 Object Lock;
- state machine **AWS Step Functions** **read-meter** (ảnh đồng hồ): **meter-prepare** (trong VPC) → **read-document** (ngoài VPC, gọi **Amazon Bedrock**) → **meter-persist** (trong VPC, ghi kết quả vào RDS chờ chủ trọ duyệt).

Lambda **notify** (ngoài VPC) gửi email qua **Amazon SES**. **Amazon CloudWatch** thu log, metric và alarm, gửi cảnh báo qua **Amazon SNS**; **AWS CloudTrail**, **Amazon GuardDuty** và **AWS Budgets** lo kiểm toán, phát hiện mối đe doạ và chi phí.

#### Các stack CDK

Tên stack theo dạng **roomledger-{stage}-{tên}**:

| Stack | Nội dung |
|---|---|
| **network** | VPC, private subnet, security group, S3 Gateway endpoint, Cognito Interface endpoint |
| **security** | CloudTrail, GuardDuty, AWS Budgets, role GitHub OIDC |
| **data** | RDS PostgreSQL, Lambda **migrate** |
| **storage** | bucket incoming, outbox, derived, evidence (Object Lock, KMS) |
| **auth** | Cognito user pool **users** và **admins**, Lambda **post-confirmation** |
| **api** | API Gateway (REST, Cognito authorizer, AWS WAF), Lambda **api** |
| **observability** | SNS topic cảnh báo, dashboard và alarm CloudWatch |
| **workflow** | rule EventBridge, hàng đợi SQS và DLQ, Lambda xử lý ảnh |
| **ai** | Step Functions **read-meter**, Lambda AI, Lambda **notify** |
| **edge** | bucket web và CloudFront (**/api/\*** chuyển tới API Gateway) |

#### Các bước của workshop

1. Cài công cụ và kiểm tra tài khoản (5.2).
2. Đóng gói Lambda, bootstrap CDK và tạo GitHub OIDC provider (5.3).
3. Deploy từng stack theo thứ tự và chạy migration cơ sở dữ liệu (5.4).
4. Kiểm thử API, Cognito, luồng ảnh, Object Lock và giám sát bằng CloudWatch (5.5).
5. Dọn sạch mọi tài nguyên, kể cả phần được giữ lại khi xoá stack (5.6).
6. Tổng kết khó khăn gặp phải và hướng phát triển (5.7).

#### Trước khi bắt đầu: mở case AWS Support

**Token Bedrock.** Tài khoản AWS mới bắt đầu với quota Bedrock **0** request và **0** token mỗi phút cho mọi mô hình, nên tính năng AI đọc đồng hồ sẽ lỗi **ThrottlingException: Too many tokens per day**. Việc duyệt có thể mất từ vài giờ đến vài ngày, vì vậy hãy gửi yêu cầu **trước khi** làm workshop:

1. Mở **AWS Support Center → Create case → Service limit increase**.
2. Chọn dịch vụ **Amazon Bedrock**, region **Asia Pacific (Sydney) ap-southeast-2**.
3. Xin tăng **Cross-region model inference requests per minute for Anthropic Claude Haiku 4.5** (**L-CCA5DF70**) và **Cross-region model inference tokens per minute for Anthropic Claude Haiku 4.5** (**L-58BE175A**), ghi rõ mục đích sử dụng (đọc ảnh đồng hồ điện, nước cho ứng dụng quản lý nhà trọ).

**Amazon SES production access.** Tài khoản mới nằm trong **SES sandbox**: chỉ gửi được email tới các địa chỉ đã xác minh trong SES. Để gửi email thông báo tới mọi người thuê và chủ nhà, mở **Amazon SES console → Account dashboard → Request production access** (thao tác này mở một case AWS Support), chọn region **ap-southeast-2**, loại thư **Transactional**, và mô tả cách RoomLedger gửi email (thông báo chỉ số đồng hồ và hoá đơn cho người dùng đã đăng ký).

#### Các luồng xử lý

Mỗi luồng có một trang riêng gồm sơ đồ luồng, các bước xử lý, dịch vụ AWS dùng kèm lý do chọn, và mục triển khai, kiểm thử tương ứng:

1. [Luồng đăng ký tài khoản](5.1.1-sign-up/)
2. [Luồng web app và gọi API](5.1.2-web-api-request/)
3. [Luồng tải ảnh lên](5.1.3-photo-upload/)
4. [Luồng AI đọc chỉ số đồng hồ](5.1.4-ai-meter-reading/)
5. [Luồng gửi email thông báo](5.1.5-notification-email/)
6. [Luồng khoá biên bản và niêm phong bằng chứng](5.1.6-evidence-seal/)
7. [Luồng giám sát, cảnh báo và ngân sách](5.1.7-monitoring-alarms/)
8. [Luồng triển khai và migration cơ sở dữ liệu](5.1.8-deploy-cicd/)