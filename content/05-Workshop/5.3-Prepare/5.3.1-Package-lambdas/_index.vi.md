---
title : "Đóng gói Lambda"
date : 2026-11-29
weight : 1
chapter : false
pre : " <b> 5.3.1 </b> "
---

1. Clone repository và chuyển sang nhánh **develop**, nơi có mã cho stage **prod**:

```powershell
git clone https://github.com/TuanRus/RoomLedger.git
cd RoomLedger
git checkout develop
```

Trong **src/infra/RoomLedger.Cdk/cdk.json**, stage **prod** gắn với nhánh **main**: role GitHub OIDC chỉ nhận token từ **main**. Khi **develop** đã merge vào **main** thì deploy từ **main**.

2. Khôi phục công cụ của repository (**dotnet-ef 8.0.33** và **Amazon.Lambda.Tools 7.0.0**, cố định trong **.config/dotnet-tools.json**):

```powershell
dotnet tool restore
```

3. Chạy script kiểm tra toolchain bằng **Git Bash** (xem 5.2). Kết quả phải kết thúc bằng **T0 RESULT: GREEN**:

```powershell
& "C:\Program Files\Git\bin\bash.exe" scripts/verify-toolchain.sh
```

Script kiểm tra SDK 8 đã được cố định, dotnet-ef và dotnet lambda chạy được, cả 11 project đều nhắm **net8.0**, và không project nào kéo EF Core, Npgsql hay ASP.NET Core bản 9.x. Sửa hết các dòng **FAIL** trước khi làm tiếp; dòng **WARN** là công cụ trên máy mà CI không cần.

4. Đóng gói hai bundle Lambda cho **arm64** (Graviton, rẻ hơn x86 khoảng 20%) vào thư mục **artifacts/** ở gốc repository:

```powershell
dotnet lambda package --project-location src/backend/src/RoomLedger.Functions -c Release -o artifacts/functions.zip --function-architecture arm64
dotnet lambda package --project-location src/backend/src/RoomLedger.Api -c Release -o artifacts/api.zip --function-architecture arm64
Get-ChildItem artifacts
```

**artifacts/** đã có trong **.gitignore** nên các gói không bao giờ bị commit.

5. Chạy unit test hạ tầng. Test kiểm tra template sinh ra: VPC không NAT, endpoint, RDS, Object Lock, IAM quyền tối thiểu, alarm và nhiều thứ khác.

```powershell
dotnet test src/infra/RoomLedger.Cdk.Tests
```

Kết quả trên máy nhóm:

| Bước | Kết quả |
|---|---|
| **verify-toolchain.sh** | **T0 RESULT: GREEN** |
| **functions.zip** | 20.9 MB |
| **api.zip** | 22 MB |
| **RoomLedger.Cdk.Tests** | Đạt 161/161, 0 lỗi |

![Toolchain, đóng gói và test hạ tầng](/images/5-Workshop/5.3.1.png)

<div align="center"><i>Hình 5.3.1.1: Toolchain, đóng gói và test hạ tầng</i></div>

Bạn đã có hai gói Lambda và bộ test hạ tầng chạy đạt.
