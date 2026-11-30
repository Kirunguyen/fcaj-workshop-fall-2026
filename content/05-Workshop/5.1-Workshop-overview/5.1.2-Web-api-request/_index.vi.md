---
title : "Luồng web app và gọi API"
date : 2026-11-29
weight : 2
chapter : false
pre : " <b> 5.1.2 </b> "
---

#### 5.1.2.1 Mục tiêu

Người dùng mở web app, đăng nhập và gọi API một cách an toàn.

#### 5.1.2.2 Sơ đồ luồng

![Luồng web app và gọi API](/images/5-Workshop/flows/flow-2-web-api-request.png)

<div align="center"><i>Hình 5.1.2: Luồng web app và gọi API</i></div>

#### 5.1.2.3 Các bước xử lý

1. Trình duyệt tải web app Angular từ **Amazon CloudFront**; CloudFront đọc bucket web qua **Origin Access Control**, bucket không public.
2. Người dùng đăng nhập bằng **Amazon Cognito** và nhận JWT.
3. Lời gọi API kèm JWT đi qua **AWS WAF** (managed rules, giới hạn tốc độ) tới **Amazon API Gateway**; Cognito authorizer kiểm tra token.
4. API Gateway gọi **api Lambda** trong private subnet; Lambda đọc ghi RDS bằng IAM token.

#### 5.1.2.4 Dịch vụ AWS và lý do chọn

+ **CloudFront + S3** - web tĩnh, có cache và HTTPS, chi phí thấp.
+ **WAF** - chặn request độc hại và spam trước khi tới Lambda.
+ **VPC không NAT** - Lambda chỉ ra ngoài qua VPC endpoint, giảm chi phí và bề mặt tấn công.

#### 5.1.2.5 Triển khai và kiểm thử

Deploy ở 5.4.3 (stack api) và 5.4.5 (stack edge). Kiểm thử ở 5.5.1.