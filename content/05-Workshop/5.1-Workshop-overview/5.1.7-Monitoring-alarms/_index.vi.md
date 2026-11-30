---
title : "Luồng giám sát, cảnh báo và ngân sách"
date : 2026-11-29
weight : 7
chapter : false
pre : " <b> 5.1.7 </b> "
---

#### 5.1.7.1 Mục tiêu

Nhóm được báo qua email ngay khi hệ thống lỗi, chậm hoặc chi phí vượt ngân sách.

#### 5.1.7.2 Sơ đồ luồng

![Luồng giám sát, cảnh báo và ngân sách](/images/5-Workshop/flows/flow-7-monitoring-alarms.png)

<div align="center"><i>Hình 5.1.7: Luồng giám sát, cảnh báo và ngân sách</i></div>

#### 5.1.7.3 Các bước xử lý

1. Lambda, API Gateway, SQS DLQ và RDS gửi metric về **Amazon CloudWatch**.
2. 16 **CloudWatch alarm** (lỗi và độ trễ API, lỗi và throttle Lambda, RDS, tuổi hàng đợi, DLQ) cùng một dashboard theo dõi các metric này.
3. Khi alarm chuyển sang ALARM, nó gửi tới **SNS alarm topic**, SNS gửi email cho nhóm.
4. **AWS Budgets** so chi phí tháng với ngưỡng, vượt ngưỡng thì gửi qua **SNS budget topic**.

#### 5.1.7.4 Dịch vụ AWS và lý do chọn

+ **CloudWatch** - có sẵn metric của mọi dịch vụ, không phải cài agent.
+ **SNS** - một topic, nhiều người nhận, thêm kênh khác dễ dàng.
+ **Budgets** - phát hiện sớm khi quên xoá tài nguyên.

#### 5.1.7.5 Triển khai và kiểm thử

Deploy ở 5.4.1 (stack security: Budgets) và 5.4.4 (stack observability). Kiểm thử ở 5.5.5.