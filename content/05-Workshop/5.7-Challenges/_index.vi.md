---
title : "Khó khăn và hướng phát triển"
date : 2026-11-29
weight : 7
chapter : false
pre : " <b> 5.7. </b> "
---

#### 5.7.1 Khó khăn gặp phải và cách xử lý

| Khó khăn | Nguyên nhân | Cách xử lý |
|---|---|---|
| Bedrock trả **ThrottlingException** ngay lần gọi đầu | Tài khoản mới có quota token Claude Haiku 4.5 bằng 0 | Mở case AWS Support xin tăng quota trước buổi demo (5.1) |
| Ảnh chỉ số đầu kỳ không được AI đọc trên AWS | Bộ đọc AI cho ảnh đầu kỳ chỉ được nối ở môi trường local | Cho ảnh đầu kỳ đi qua state machine **read-meter** sẵn có (meter-prepare → read-document → meter-persist) |
| Người thuê không xem được bản scan hợp đồng | File hợp đồng kẹt ở trạng thái chờ upload | Lambda **photo-ingest** đánh dấu file hợp đồng đã nhận khi có sự kiện S3 |
| AI trả kết quả rỗng với ảnh đồng hồ điện | Giới hạn token đầu ra của mô hình quá thấp | Tăng giới hạn token đầu ra |
| Lambda trong VPC khởi động chậm (7–9 giây) | Bộ nhớ 512 MB, CPU cấp theo bộ nhớ | Tăng bộ nhớ lên 1024 MB |
| Alarm **rds-freeable-memory** luôn ở trạng thái ALARM | Ngưỡng mặc định quá cao với **db.t4g.micro** | Hạ ngưỡng cho instance micro hoặc dùng **db.t4g.small** |
| Migration đầu tiên trên database mới lỗi **28P01** | Chưa có user IAM trong PostgreSQL | Gửi mật khẩu master RDS một lần (**BootstrapPassword**) để tạo user IAM |
| **cdk destroy** báo **DELETE_FAILED** ở stack edge và storage | Bucket có versioning vẫn còn object | Làm rỗng bucket trước khi xoá stack (5.6) |

#### 5.7.2 Bài học rút ra

+ **Kiểm tra quota trước** - quota mặc định của dịch vụ mới (Bedrock) có thể bằng 0, cần xin tăng sớm vì AWS Support mất vài ngày.
+ **Môi trường local khác AWS** - tính năng chạy được ở local vẫn phải kiểm thử lại trên AWS, nhất là phần được nối bằng sự kiện.
+ **Dọn dẹp cũng cần kịch bản** - bucket có versioning và tài nguyên RETAIN phải xoá riêng, nếu không vẫn phát sinh chi phí.

#### 5.7.3 Hướng phát triển

+ **Đối soát chuyển khoản** - tự động khớp giao dịch ngân hàng với hoá đơn.
+ **Khấu trừ khi trả phòng** - ghi từng khoản khấu trừ và xuất biên bản tất toán PDF.
+ **Thông báo Zalo** - gửi hoá đơn và nhắc thanh toán qua Zalo ngoài email.
+ **Ứng dụng di động** - chụp ảnh đồng hồ và thanh toán ngay trên điện thoại.
