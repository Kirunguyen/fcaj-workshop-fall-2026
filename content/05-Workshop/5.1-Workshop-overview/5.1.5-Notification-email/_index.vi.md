---
title : "Luồng gửi email thông báo"
date : 2026-11-29
weight : 5
chapter : false
pre : " <b> 5.1.5 </b> "
---

#### 5.1.5.1 Mục tiêu

Sự kiện nghiệp vụ (lời mời, hoá đơn, chỉ số mới) được gửi thành email cho người dùng.

#### 5.1.5.2 Sơ đồ luồng

![Luồng gửi email thông báo](/images/5-Workshop/flows/flow-5-notification-email.png)

<div align="center"><i>Hình 5.1.5: Luồng gửi email thông báo</i></div>

#### 5.1.5.3 Các bước xử lý

1. api Lambda hoặc meter-persist ghi một file sự kiện vào bucket **outbox** (events/...).
2. S3 phát Object Created; **EventBridge** lọc theo tiền tố khoá.
3. Rule gọi **notify Lambda** (ngoài VPC) đọc sự kiện và soạn email.
4. **Amazon SES** gửi email từ địa chỉ đã xác minh tới người dùng.
5. Nếu gọi Lambda thất bại sau 2 lần thử, sự kiện vào **SQS DLQ**.

#### 5.1.5.4 Dịch vụ AWS và lý do chọn

+ **Outbox pattern** - giao dịch database và việc gửi email tách rời, email lỗi không làm hỏng giao dịch.
+ **SES** - chi phí rất thấp; tài khoản mới ở sandbox, cần xin production access (5.1).
+ **IAM giới hạn** - notify chỉ được gửi từ đúng địa chỉ người gửi (ses:FromAddress).

#### 5.1.5.5 Triển khai và kiểm thử

Deploy ở 5.4.4 (stack ai), địa chỉ SES xác minh ở 5.2. Kiểm thử ở 5.5.3.