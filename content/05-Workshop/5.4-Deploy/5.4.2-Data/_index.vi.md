---
title : "Data và migration cơ sở dữ liệu"
date : 2026-11-29
weight : 2
chapter : false
pre : " <b> 5.4.2 </b> "
---

#### 5.4.2.1 Deploy RDS

```powershell
cdk deploy roomledger-$STAGE-data @CTX --require-approval never
aws rds describe-db-instances --db-instance-identifier roomledger-$STAGE --query "DBInstances[0].{Class:DBInstanceClass,Engine:EngineVersion,MultiAZ:MultiAZ,Storage:AllocatedStorage,IamAuth:IAMDatabaseAuthenticationEnabled,Public:PubliclyAccessible,Encrypted:StorageEncrypted,Status:DBInstanceStatus}" --output table
```

Tạo RDS là bước lâu nhất: **12,6 phút** với Single-AZ trên tài khoản nhóm; Multi-AZ (**prod**) mất khoảng 20–30 phút. Kết quả mong đợi: **db.t4g.micro**, PostgreSQL 16, 20 GB, **IamAuth: True**, **Public: False**, **Encrypted: True**, và **MultiAZ: False** với dev (**True** với prod).

![Deploy data và cấu hình RDS](/images/5-Workshop/5.4.2-data-rds.png)

<div align="center"><i>Hình 5.4.2.1: Deploy data và cấu hình RDS</i></div>

#### 5.4.2.2 Chạy migration

Database lúc đầu còn trống. Lambda **roomledger-&lt;stage&gt;-migrate** chạy trong VPC, đăng nhập bằng **RDS IAM authentication** với user **roomledger_migrator**, chạy script EF Core idempotent, rồi cấp quyền cho **roomledger_app** là user mà các Lambda khác dùng. Với database **mới**, hai user này chưa tồn tại, nên lần chạy **đầu tiên** phải gửi kèm mật khẩu master RDS (đọc từ Secrets Manager) trong trường **BootstrapPassword** để tạo chúng. Lambda không có quyền đọc secret và không ghi mật khẩu ra log.

Chạy ở thư mục gốc repository:

```powershell
$env:ROOMLEDGER_DB = "Host=localhost;Database=design;Username=postgres;Password=postgres"   # chỉ dùng lúc sinh script, không kết nối DB
dotnet ef migrations script --idempotent --no-transactions --project src/backend/src/RoomLedger.Infrastructure --startup-project src/backend/src/RoomLedger.Infrastructure -o migrate.sql

$SECRET_ARN = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-data --query "Stacks[0].Outputs[?OutputKey=='DbSecretArn'].OutputValue" --output text
$pw = (aws secretsmanager get-secret-value --secret-id $SECRET_ARN --query SecretString --output text | ConvertFrom-Json).password   # chỉ lần đầu, không in ra
$json = @{ Sql = [IO.File]::ReadAllText("$PWD\migrate.sql"); BootstrapPassword = $pw } | ConvertTo-Json -Compress
[IO.File]::WriteAllText("$PWD\migrate-payload.json", $json)
Remove-Variable pw, json

aws lambda invoke --function-name roomledger-$STAGE-migrate --cli-binary-format raw-in-base64-out --cli-read-timeout 180 --payload file://migrate-payload.json migrate-out.json
Get-Content migrate-out.json
Remove-Item migrate-payload.json, migrate-out.json
```

Kết quả mong đợi: **"OK"**. Script idempotent nên chạy lại vẫn an toàn; từ lần thứ hai bỏ **BootstrapPassword**. Xoá file payload ngay vì nó chứa mật khẩu.

![Migration](/images/5-Workshop/5.4.2-migrate.png)

<div align="center"><i>Hình 5.4.2.2: Migration</i></div>

**Lỗi nhóm gặp:**
1. **JsonSerializerException ... Path: $.Sql**: trong Windows PowerShell 5.1, **Get-Content -Raw** trả về chuỗi kèm thuộc tính phụ (**PSPath**, **PSDrive**...), nên **ConvertTo-Json** biến nó thành object. Đọc file bằng **[IO.File]::ReadAllText**.
2. **28P01: password authentication failed for user "roomledger_migrator"**: database mới, chưa có user IAM. Gửi **BootstrapPassword** ở lần chạy đầu như trên.

Cả hai lỗi đều chưa chạy câu SQL nào nên database không bị ảnh hưởng.

Nếu migration vẫn lỗi, xem log Lambda:

```powershell
aws logs tail /aws/lambda/roomledger-$STAGE-migrate --since 10m
```
