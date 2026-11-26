---
title: "4.5.3 Deploy Data and Run the Migration"
weight: 5
---

This section deploys the RDS PostgreSQL database and initializes it.

Deploy RDS
Deploy the database stack from your terminal. Note: RDS Multi-AZ takes about 20–30 minutes to create.

bash
cdk deploy roomledger-prod-data $CTX
Verify RDS Configuration (Console)
In the AWS Console search bar, type RDS and select it.

In the left navigation pane, choose Databases.

Click on the roomledger-prod database.

Review the Configuration tab. Verify the following:

Instance class: db.t4g.micro

Multi-AZ: Yes

Storage: 20 GiB

IAM DB authentication: Enabled

Publicly accessible: No

Encryption: Enabled

Deletion protection: Enabled

Run the Migration
The database starts empty. You must generate the EF Core migration script locally, wrap it in JSON, and invoke the migrate Lambda.

From your repository root, generate the script:

bash
ROOMLEDGER_DB="Host=localhost;Database=design;Username=postgres;Password=postgres" \
dotnet ef migrations script --idempotent --no-transactions \
--project src/backend/src/RoomLedger.Infrastructure \
--startup-project src/backend/src/RoomLedger.Infrastructure \
-o migrate.sql
Wrap it in JSON and invoke the Lambda:

bash
jq -Rs '{Sql: .}' migrate.sql > migrate-payload.json
aws lambda invoke --function-name roomledger-prod-migrate \
--cli-binary-format raw-in-base64-out --cli-read-timeout 180 \
--payload file://migrate-payload.json migrate-out.json
Check migrate-out.json to ensure it returned "OK".

[!NOTE]
Alternative Console Testing: You can technically paste the contents of migrate-payload.json into the Test tab of the Lambda in the AWS Console. However, EF Core migration scripts are often too large for the console's inline JSON editor. Using the CLI here is highly recommended.
