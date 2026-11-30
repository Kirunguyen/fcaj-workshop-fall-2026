---
title: "Workshop"
date: 2026-11-29
weight: 5
chapter: false
pre: " <b> 5. </b> "
---

# Triển khai RoomLedger lên AWS bằng AWS CDK

#### Tổng quan

**RoomLedger** là ứng dụng quản lý nhà trọ serverless trên AWS: chủ trọ và người thuê dùng chung hợp đồng, biên bản ảnh nhận phòng được khoá bằng S3 Object Lock, chỉ số điện nước hằng tháng do **Amazon Bedrock (Claude Haiku 4.5)** đọc, hoá đơn và bước kết thúc hợp đồng. Toàn bộ hạ tầng viết bằng **AWS CDK (C#)** trong **src/infra/RoomLedger.Cdk**, nên không phải tạo tài nguyên bằng tay trên console.

Trong workshop này, bạn triển khai toàn bộ hệ thống ở **ap-southeast-2 (Sydney)** từ mã nguồn bằng Windows PowerShell, kiểm thử bằng cURL và AWS CLI, giám sát bằng Amazon CloudWatch, rồi dọn sạch mọi tài nguyên.

Điểm chính của kiến trúc:

+ **VPC không NAT Gateway** - Lambda trong private subnet đi tới S3 qua **Gateway endpoint** miễn phí và tới Cognito qua **Interface endpoint**; Lambda AI và Lambda gửi email chạy ngoài VPC.
+ **RDS for PostgreSQL** - Lambda đăng nhập bằng **RDS IAM authentication**, không có mật khẩu trong code hay cấu hình.
+ **Hướng sự kiện** - ảnh đi S3 → EventBridge → SQS / Step Functions → Lambda, có dead-letter queue và alarm CloudWatch.
+ **Bằng chứng không sửa được** - ảnh đã khoá được chép sang bucket evidence có **S3 Object Lock**.

#### Nội dung

1. [Giới thiệu](5.1-workshop-overview/)
2. [Các bước chuẩn bị](5.2-prerequisite/)
3. [Chuẩn bị mã nguồn và tài khoản](5.3-prepare/)
4. [Deploy các stack](5.4-deploy/)
5. [Kiểm thử và giám sát](5.5-test-monitor/)
6. [Dọn dẹp tài nguyên](5.6-clean-up/)
7. [Khó khăn và hướng phát triển](5.7-challenges/)
