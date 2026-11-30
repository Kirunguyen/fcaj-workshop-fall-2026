---
title : "Package the Lambdas"
date : 2026-11-29
weight : 1
chapter : false
pre : " <b> 5.3.1 </b> "
---

1. Clone the repository and switch to the **develop** branch, which contains the **prod** stage code:

```powershell
git clone https://github.com/TuanRus/RoomLedger.git
cd RoomLedger
git checkout develop
```

In **src/infra/RoomLedger.Cdk/cdk.json**, stage **prod** is mapped to the **main** branch: the GitHub OIDC role only accepts tokens from **main**. Once **develop** is merged into **main**, deploy from **main**.

2. Restore the repository tools (**dotnet-ef 8.0.33** and **Amazon.Lambda.Tools 7.0.0**, pinned in **.config/dotnet-tools.json**):

```powershell
dotnet tool restore
```

3. Run the toolchain check with **Git Bash** (see 5.2). The output must end with **T0 RESULT: GREEN**:

```powershell
& "C:\Program Files\Git\bin\bash.exe" scripts/verify-toolchain.sh
```

The script checks that SDK 8 is pinned, that dotnet-ef and dotnet lambda run, that all 11 projects target **net8.0**, and that no project resolves EF Core, Npgsql or ASP.NET Core 9.x. Fix any **FAIL** line before continuing; **WARN** lines are machine tools that CI does not need.

4. Package both Lambda bundles for **arm64** (Graviton, about 20% cheaper than x86) into **artifacts/** at the repository root:

```powershell
dotnet lambda package --project-location src/backend/src/RoomLedger.Functions -c Release -o artifacts/functions.zip --function-architecture arm64
dotnet lambda package --project-location src/backend/src/RoomLedger.Api -c Release -o artifacts/api.zip --function-architecture arm64
Get-ChildItem artifacts
```

**artifacts/** is listed in **.gitignore**, so the packages are never committed.

5. Run the infrastructure unit tests. They check the generated templates: VPC without NAT, endpoints, RDS, Object Lock, IAM least privilege, alarms and more.

```powershell
dotnet test src/infra/RoomLedger.Cdk.Tests
```

Result on our machine:

| Step | Result |
|---|---|
| **verify-toolchain.sh** | **T0 RESULT: GREEN** |
| **functions.zip** | 20.9 MB |
| **api.zip** | 22 MB |
| **RoomLedger.Cdk.Tests** | Passed 161/161, 0 failed |

![Toolchain, packaging and infra tests](/images/5-Workshop/5.3.1.png)

<div align="center"><i>Figure 5.3.1.1: Toolchain, packaging and infra tests</i></div>

You now have both Lambda packages and a passing infrastructure test suite.
