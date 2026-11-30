---
title : "Luồng AI đọc chỉ số đồng hồ"
date : 2026-11-29
weight : 4
chapter : false
pre : " <b> 5.1.4 </b> "
---

#### 5.1.4.1 Mục tiêu

Ảnh đồng hồ điện, nước được AI đọc thành chỉ số để chủ trọ duyệt, không phải gõ tay.

#### 5.1.4.2 Sơ đồ luồng

![Luồng AI đọc chỉ số đồng hồ](/images/5-Workshop/flows/flow-4-ai-meter-reading.png)

<div align="center"><i>Hình 5.1.4: Luồng AI đọc chỉ số đồng hồ</i></div>

#### 5.1.4.3 Các bước xử lý

1. Chủ trọ tải ảnh đồng hồ lên bucket **incoming**.
2. EventBridge bắt sự kiện Object Created và khởi chạy state machine **AWS Step Functions** read-meter.
3. **meter-prepare** (trong VPC) tìm bản ghi ảnh trong RDS.
4. **read-document** (ngoài VPC) đọc prompt và model id từ **SSM Parameter Store**, gọi **Amazon Bedrock** (Claude Haiku 4.5) để đọc chỉ số.
5. **meter-persist** (trong VPC) lưu kết quả vào RDS chờ chủ trọ duyệt; ảnh không đọc được chuyển sang duyệt tay.
6. Nếu không khởi chạy được sau 2 lần thử, sự kiện vào **SQS DLQ** và có alarm.

#### 5.1.4.4 Dịch vụ AWS và lý do chọn

+ **Step Functions** - mỗi bước có retry và nhánh lỗi riêng, dễ theo dõi trên console.
+ **Bedrock** - dùng mô hình có sẵn, trả theo token, không phải tự host mô hình.
+ **Tách trong/ngoài VPC** - chỉ Lambda gọi Bedrock ra ngoài VPC, Lambda chạm database thì ở trong private subnet.

#### 5.1.4.5 Triển khai và kiểm thử

Deploy ở 5.4.4 (stack ai). Kiểm thử ở 5.5.3.