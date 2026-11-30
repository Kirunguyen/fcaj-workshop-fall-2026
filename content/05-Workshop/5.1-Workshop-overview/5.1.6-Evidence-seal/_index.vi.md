---
title : "Luồng khoá biên bản và niêm phong bằng chứng"
date : 2026-11-29
weight : 6
chapter : false
pre : " <b> 5.1.6 </b> "
---

#### 5.1.6.1 Mục tiêu

Khi biên bản nhận phòng bị khoá, ảnh được niêm phong để không ai sửa hay xoá được, dùng làm bằng chứng khi trả phòng.

#### 5.1.6.2 Sơ đồ luồng

![Luồng khoá biên bản và niêm phong bằng chứng](/images/5-Workshop/flows/flow-6-evidence-seal.png)

<div align="center"><i>Hình 5.1.6: Luồng khoá biên bản và niêm phong bằng chứng</i></div>

#### 5.1.6.3 Các bước xử lý

1. Chủ trọ khoá biên bản qua API; api Lambda ghi sự kiện InspectionLocked vào bucket **outbox**.
2. **EventBridge** gọi **evidence-seal Lambda**.
3. Lambda kiểm tra SHA-256 ảnh gốc trong bucket incoming, chép sang bucket **evidence** (S3 Object Lock GOVERNANCE, mã hoá **AWS KMS**) rồi kiểm tra lại SHA-256.
4. Lambda ghi trạng thái SEALED và version id vào RDS; ảnh sai hash không được chép và có bản ghi audit.
5. **AWS CloudTrail** ghi data event trên bucket evidence; **Amazon GuardDuty** theo dõi truy cập S3 bất thường.

#### 5.1.6.4 Dịch vụ AWS và lý do chọn

+ **S3 Object Lock** - ghi một lần, không xoá được trong thời hạn giữ, đúng yêu cầu bằng chứng.
+ **KMS** - khoá riêng cho bucket evidence, có thể audit việc dùng khoá.
+ **CloudTrail + GuardDuty** - biết ai đã đọc hoặc cố xoá bằng chứng.

#### 5.1.6.5 Triển khai và kiểm thử

Deploy ở 5.4.1 (stack security), 5.4.3 (stack storage) và 5.4.4 (stack workflow). Kiểm thử ở 5.5.4.