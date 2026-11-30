---
title : "Luồng đăng ký tài khoản"
date : 2026-11-29
weight : 1
chapter : false
pre : " <b> 5.1.1 </b> "
---

#### 5.1.1.1 Mục tiêu

Người dùng mới (chủ trọ hoặc người thuê) tạo tài khoản và có ngay một bản ghi tài khoản trong cơ sở dữ liệu.

#### 5.1.1.2 Sơ đồ luồng

![Luồng đăng ký tài khoản](/images/5-Workshop/flows/flow-1-sign-up.png)

<div align="center"><i>Hình 5.1.1: Luồng đăng ký tài khoản</i></div>

#### 5.1.1.3 Các bước xử lý

1. Người dùng đăng ký bằng email trên web app; **Amazon Cognito** (users pool) gửi mã xác nhận.
2. Sau khi xác nhận email, Cognito gọi trigger **post-confirmation Lambda**.
3. Lambda chạy trong private subnet, đăng nhập **Amazon RDS for PostgreSQL** bằng RDS IAM authentication và tạo bản ghi tài khoản.

#### 5.1.1.4 Dịch vụ AWS và lý do chọn

+ **Amazon Cognito** - dịch vụ quản lý người dùng có sẵn, không phải tự lưu mật khẩu; admins pool bắt buộc MFA.
+ **AWS Lambda** - chỉ chạy khi có người đăng ký, không tốn tiền lúc rảnh.
+ **RDS IAM authentication** - không có mật khẩu database trong code.

#### 5.1.1.5 Triển khai và kiểm thử

Deploy ở 5.4.3 (stack auth). Kiểm thử ở 5.5.2.