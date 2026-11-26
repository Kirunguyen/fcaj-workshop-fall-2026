---
title: "4.4 Backend Setup"
weight: 4
---

// BACKEND SETUP HERE

From source code to CloudFormation
CDK reads the C# code in src/infra/RoomLedger.Cdk, generates an AWS CloudFormation template for each stack, then deploys it. The Lambdas in the templates take their code from two prebuilt zip packages:

artifacts/functions.zip - the RoomLedger.Functions project (migrate, post-confirmation, photo-ingest, photo-derive, evidence-seal, render-pdf).

artifacts/api.zip - the RoomLedger.Api project (ASP.NET Core minimal API on Lambda).

If either file is missing, cdk synth stops and prints the command to run. Before deploying, the account must be bootstrapped for CDK and must have a GitHub OIDC provider (SecurityStack references an existing provider and does not create one).

Content
5.3.1 Get the source and package the Lambdas

5.3.2 Bootstrap CDK and create the OIDC provider

5.3.1 Get the source and package the Lambdas
Clone the repository and switch to the develop branch, which contains the prod stage code:

bash
git clone <https://github.com/TuanRus/RoomLedger.git>
cd RoomLedger
git checkout develop
In cdk.json, stage prod is mapped to the main branch (the GitHub OIDC role only accepts tokens from main). Once develop is merged into main, deploy from main.

Restore the repository tools (dotnet-ef 8.0.33 and Amazon.Lambda.Tools 7.0.0, pinned in .config/dotnet-tools.json):

bash
dotnet tool restore
Run the toolchain check. The output must end with T0 RESULT: GREEN:

bash
bash scripts/verify-toolchain.sh
The script checks SDK 8, dotnet-ef 8 and that no project resolves EF Core or Npgsql 9.x.

WARN lines are machine tools that CI does not need and can be ignored. Fix any FAIL line before continuing.

<https://images/5-Workshop/5.3-Prepare/toolchain-green.png>

Package both Lambda bundles into artifacts/ at the repository root:

bash
dotnet lambda package --project-location src/backend/src/RoomLedger.Functions -c Release -o artifacts/functions.zip
dotnet lambda package --project-location src/backend/src/RoomLedger.Api -c Release -o artifacts/api.zip
ls -lh artifacts/
Run the infrastructure unit tests. They check the generated templates (VPC without NAT, endpoints, RDS, Object Lock, IAM permissions...):

bash
dotnet test src/infra/RoomLedger.Cdk.Tests
<https://images/5-Workshop/5.3-Prepare/infra-tests.png>

You now have both Lambda packages and a passing infrastructure test suite.
