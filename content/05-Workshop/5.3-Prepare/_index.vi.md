---
title : "Chuẩn bị mã nguồn và tài khoản"
date : 2026-11-29
weight : 3
chapter : false
pre : " <b> 5.3. </b> "
---

#### Từ mã nguồn tới CloudFormation

CDK đọc mã C# trong **src/infra/RoomLedger.Cdk**, sinh template **AWS CloudFormation** cho từng stack rồi deploy. Các Lambda trong template lấy mã từ hai gói zip build sẵn:

- **artifacts/functions.zip** - project **RoomLedger.Functions**: migration cơ sở dữ liệu, Cognito post-confirmation, luồng xử lý ảnh, AI đọc đồng hồ và gửi thông báo.
- **artifacts/api.zip** - project **RoomLedger.Api** (ASP.NET Core minimal API chạy trên Lambda).

Thiếu một trong hai file thì **cdk synth** dừng và in ra lệnh cần chạy. Trước khi deploy, tài khoản còn phải được **bootstrap** cho CDK và phải có **GitHub OIDC provider**: stack **roomledger-prod-security** chỉ tham chiếu provider sẵn có, không tự tạo.

#### Nội dung

1. [Đóng gói Lambda](5.3.1-package-lambdas/)
2. [Bootstrap CDK và tạo OIDC provider](5.3.2-bootstrap-cdk/)
