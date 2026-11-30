---
title : "Luồng triển khai và migration cơ sở dữ liệu"
date : 2026-11-29
weight : 8
chapter : false
pre : " <b> 5.1.8 </b> "
---

#### 5.1.8.1 Mục tiêu

Hạ tầng được triển khai bằng code, không có access key lâu dài, và cơ sở dữ liệu được cập nhật schema an toàn.

#### 5.1.8.2 Sơ đồ luồng

![Luồng triển khai và migration cơ sở dữ liệu](/images/5-Workshop/flows/flow-8-deploy-cicd.png)

<div align="center"><i>Hình 5.1.8: Luồng triển khai và migration cơ sở dữ liệu</i></div>

#### 5.1.8.3 Các bước xử lý

1. Lập trình viên push code (hoặc chạy cdk deploy từ máy).
2. **GitHub Actions** lấy OIDC token và gọi AssumeRoleWithWebIdentity vào **IAM role** chỉ tin đúng repository và nhánh.
3. **AWS CDK** tổng hợp và **AWS CloudFormation** triển khai 10 stack.
4. Sau khi deploy, chạy **migrate Lambda** với file migrate.sql; Lambda áp dụng migration EF Core idempotent vào RDS.
5. Chỉ lần đầu trên database mới, Lambda nhận mật khẩu master từ **Secrets Manager** để tạo user IAM.

#### 5.1.8.4 Dịch vụ AWS và lý do chọn

+ **IaC với CDK (C#)** - tái lập được, review được, 161 unit test cho hạ tầng.
+ **OIDC** - không có access key lưu trong GitHub.
+ **Migration idempotent** - chạy lại nhiều lần vẫn an toàn.

#### 5.1.8.5 Triển khai và kiểm thử

Chuẩn bị ở 5.3.2 (bootstrap CDK, GitHub OIDC); migration ở 5.4.2.