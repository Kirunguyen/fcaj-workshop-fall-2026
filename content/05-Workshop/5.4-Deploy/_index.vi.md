---
title : "Deploy các stack"
date : 2026-11-29
weight : 4
chapter : false
pre : " <b> 5.4. </b> "
---

#### Chọn stage: 1 AZ (dev) hay 2 AZ (prod)

Cùng một mã CDK dựng được hai cấu hình, chọn bằng giá trị context **stage**:

- **1 AZ → stage=dev**: rẻ hơn, dọn dẹp dễ. Dùng cho demo và khi làm theo workshop này.
- **2 AZ → stage=prod**: tính sẵn sàng cao, đúng như sơ đồ kiến trúc.

| | **dev** (1 AZ) | **prod** (2 AZ) |
|---|---|---|
| Tên stack | **roomledger-dev-\*** | **roomledger-prod-\*** |
| Cognito Interface endpoint | 1 AZ | 2 AZ |
| RDS PostgreSQL | Single-AZ, backup 1 ngày, không bật deletion protection | Multi-AZ, backup 7 ngày, bật deletion protection |
| Object Lock bucket evidence | GOVERNANCE, 1 ngày | GOVERNANCE, 365 ngày |
| Bucket, user pool, log group khi xoá stack | Bị xoá theo (**DESTROY**, tự xoá object), **trừ bucket evidence và khoá KMS của nó** luôn được giữ lại (**RETAIN**) | Được giữ lại (**RETAIN**), phải dọn tay |
| Role GitHub OIDC chấp nhận | nhánh **develop** | nhánh **main** |

Ảnh chụp trong 5.4 lấy từ lần deploy của nhóm với **stage=dev**. Với **prod**, chạy đúng các lệnh này với **$STAGE = "prod"**.

#### Biến dùng chung

Mở PowerShell tại **src\infra\RoomLedger.Cdk** và đặt các biến sau một lần. Mọi lệnh trong 5.4 đều dùng chúng.

```powershell
cd src\infra\RoomLedger.Cdk
$env:AWS_REGION = "ap-southeast-2"
$env:JSII_SILENCE_WARNING_UNTESTED_NODE_VERSION = "1"
$STAGE = "dev"     # 1 AZ; đổi thành "prod" cho 2 AZ
$CTX = @("-c","stage=$STAGE","-c","webOrigin=https://example.com","-c","budgetAlertEmail=<email nhận cảnh báo>","-c","monthlyBudgetUsd=100","-c","sesSender=<email SES đã xác minh>")
```

- **webOrigin**: origin của web app, dùng cho CORS và cho đường dẫn trong email. Bắt buộc với **prod**, và với **dev** khi có **sesSender**.
- **budgetAlertEmail** và **monthlyBudgetUsd**: AWS Budgets gửi email khi chi phí vượt mức.
- **sesSender**: địa chỉ đã xác minh trong SES (xem 5.2).

#### Thứ tự deploy

Deploy từng stack **theo tên**, đúng thứ tự dưới đây, không dùng **cdk deploy --all**:

1. [Network và Security](5.4.1-network-security/)
2. [Data và migration cơ sở dữ liệu](5.4.2-data/)
3. [Storage, Auth và Api](5.4.3-storage-auth-api/)
4. [Observability, Workflow và AI](5.4.4-observability-workflow-ai/)
5. [Edge (CloudFront)](5.4.5-edge/)
