---
title : "Data and the database migration"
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

Creating RDS takes the longest: **12.6 minutes** for Single-AZ in our account; Multi-AZ (**prod**) takes about 20–30 minutes. Expected result: **db.t4g.micro**, PostgreSQL 16, 20 GB, **IamAuth: True**, **Public: False**, **Encrypted: True**, and **MultiAZ: False** for dev (**True** for prod).

![Deploy data and RDS configuration](/images/5-Workshop/5.4.2-data-rds.png)

<div align="center"><i>Figure 5.4.2.1: Deploy data and RDS configuration</i></div>

#### 5.4.2.2 Run the migration

The database starts empty. The **roomledger-&lt;stage&gt;-migrate** Lambda runs inside the VPC, signs in with **RDS IAM authentication** as **roomledger_migrator**, runs the idempotent EF Core script, and grants access to **roomledger_app**, the user the other Lambdas sign in as. On a **new** database these two users do not exist yet, so the **first** run also sends the RDS master password (read from Secrets Manager) as **BootstrapPassword** to create them. The Lambda has no permission to read the secret and never logs it.

Run from the repository root:

```powershell
$env:ROOMLEDGER_DB = "Host=localhost;Database=design;Username=postgres;Password=postgres"   # design-time only, no connection is made
dotnet ef migrations script --idempotent --no-transactions --project src/backend/src/RoomLedger.Infrastructure --startup-project src/backend/src/RoomLedger.Infrastructure -o migrate.sql

$SECRET_ARN = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-data --query "Stacks[0].Outputs[?OutputKey=='DbSecretArn'].OutputValue" --output text
$pw = (aws secretsmanager get-secret-value --secret-id $SECRET_ARN --query SecretString --output text | ConvertFrom-Json).password   # first run only, never print it
$json = @{ Sql = [IO.File]::ReadAllText("$PWD\migrate.sql"); BootstrapPassword = $pw } | ConvertTo-Json -Compress
[IO.File]::WriteAllText("$PWD\migrate-payload.json", $json)
Remove-Variable pw, json

aws lambda invoke --function-name roomledger-$STAGE-migrate --cli-binary-format raw-in-base64-out --cli-read-timeout 180 --payload file://migrate-payload.json migrate-out.json
Get-Content migrate-out.json
Remove-Item migrate-payload.json, migrate-out.json
```

Expected: **"OK"**. The script is idempotent, so later runs are safe; leave out **BootstrapPassword** after the first run. Delete the payload file right away because it contains the password.

![Migration](/images/5-Workshop/5.4.2-migrate.png)

<div align="center"><i>Figure 5.4.2.2: Migration</i></div>

**Issues we hit:**
1. **JsonSerializerException ... Path: $.Sql**: in Windows PowerShell 5.1, **Get-Content -Raw** returns a string with extra properties (**PSPath**, **PSDrive**...), so **ConvertTo-Json** turns it into an object. Read the file with **[IO.File]::ReadAllText** instead.
2. **28P01: password authentication failed for user "roomledger_migrator"**: the database was new and the IAM users did not exist. Send **BootstrapPassword** on the first run as shown above.

Neither error ran any SQL, so the database was not affected.

If the migration still fails, read the Lambda log:

```powershell
aws logs tail /aws/lambda/roomledger-$STAGE-migrate --since 10m
```
