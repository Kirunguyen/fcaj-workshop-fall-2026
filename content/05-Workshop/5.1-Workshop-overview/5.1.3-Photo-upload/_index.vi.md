---
title : "Luồng tải ảnh lên"
date : 2026-11-29
weight : 3
chapter : false
pre : " <b> 5.1.3 </b> "
---

#### 5.1.3.1 Mục tiêu

Ảnh (biên bản nhận phòng, hợp đồng, đồng hồ) được tải thẳng lên S3 rồi xử lý bất đồng bộ.

#### 5.1.3.2 Sơ đồ luồng

![Luồng tải ảnh lên](/images/5-Workshop/flows/flow-3-photo-upload.png)

<div align="center"><i>Hình 5.1.3: Luồng tải ảnh lên</i></div>

#### 5.1.3.3 Các bước xử lý

1. Web app xin **presigned URL** qua API; api Lambda trả URL có thời hạn ngắn.
2. Trình duyệt PUT ảnh thẳng vào bucket **incoming**, không đi qua Lambda.
3. S3 phát sự kiện Object Created tới **Amazon EventBridge**, rule gọi **photo-ingest Lambda** ghi nhận ảnh vào RDS.
4. photo-ingest ghi sự kiện PhotoReceived vào bucket **outbox**; EventBridge chuyển nó vào **SQS photo queue**.
5. **photo-derive Lambda** đọc hàng đợi và tạo ảnh thu nhỏ vào bucket **derived**.

#### 5.1.3.4 Dịch vụ AWS và lý do chọn

+ **Presigned URL** - file lớn không đi qua API Gateway (giới hạn 10 MB) và không tốn thời gian Lambda.
+ **Outbox bucket** - Lambda trong VPC phát sự kiện qua S3 Gateway endpoint miễn phí, không cần endpoint EventBridge.
+ **SQS + DLQ** - tách tải, tự thử lại, lỗi không bị mất.

#### 5.1.3.5 Triển khai và kiểm thử

Deploy ở 5.4.3 (stack storage) và 5.4.4 (stack workflow). Kiểm thử ở 5.5.3.