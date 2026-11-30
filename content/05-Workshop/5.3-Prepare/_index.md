---
title : "Prepare the source and account"
date : 2026-11-29
weight : 3
chapter : false
pre : " <b> 5.3. </b> "
---

#### From source code to CloudFormation

CDK reads the C# code in **src/infra/RoomLedger.Cdk**, generates an **AWS CloudFormation** template for each stack, then deploys it. The Lambdas in the templates take their code from two prebuilt zip packages:

- **artifacts/functions.zip** - the **RoomLedger.Functions** project: database migration, Cognito post-confirmation, the photo pipeline, AI meter reading and notifications.
- **artifacts/api.zip** - the **RoomLedger.Api** project (ASP.NET Core minimal API on Lambda).

If either file is missing, **cdk synth** stops and prints the command to run. Before deploying, the account must also be **bootstrapped** for CDK and must have a **GitHub OIDC provider**: **roomledger-prod-security** references an existing provider and does not create one.

#### Content

1. [Package the Lambdas](5.3.1-package-lambdas/)
2. [Bootstrap CDK and create the OIDC provider](5.3.2-bootstrap-cdk/)
