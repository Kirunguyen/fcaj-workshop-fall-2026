---
title: "4.3 Prepare the source and account"
weight: 3
---

#### From source code to CloudFormation

CDK reads the C# code in `src/infra/RoomLedger.Cdk`, generates an **AWS CloudFormation** template for each stack, then deploys it. The Lambdas in the templates take their code from two prebuilt zip packages:

- `artifacts/functions.zip` - the `RoomLedger.Functions` project (migrate, post-confirmation, photo-ingest, photo-derive, evidence-seal, read-document, meter-prepare, meter-persist, notify).
- `artifacts/api.zip` - the `RoomLedger.Api` project (ASP.NET Core minimal API on Lambda).

If either file is missing, `cdk synth` stops and prints the command to run. Before deploying, the account must be **bootstrapped** for CDK and must have a **GitHub OIDC provider** (SecurityStack references an existing provider and does not create one).

#### Content

- [5.3.1 Get the source and package the Lambdas](#531-get-the-source-and-package-the-lambdas)
- [5.3.2 Bootstrap CDK and create the OIDC provider](#532-bootstrap-cdk-and-create-the-oidc-provider)

### 5.3.1 Get the source and package the Lambdas

1. Clone the repository and switch to the **develop** branch, which contains the `prod` stage code:

   ```bash
    git clone https://github.com/TuanRus/RoomLedger.git
    cd RoomLedger
    git checkout develop
   ```

   - In `cdk.json`, stage `prod` is mapped to the `main` branch (the GitHub OIDC role only accepts tokens from `main`). Once `develop` is merged into `main`, deploy from `main`.

2. Restore the repository tools (**dotnet-ef 8.0.33** and **Amazon.Lambda.Tools 7.0.0**, pinned in `.config/dotnet-tools.json`):

   ```bash
   dotnet tool restore
   ```

3. Run the toolchain check. The output must end with `T0 RESULT: GREEN`:

   ```bash
   bash scripts/verify-toolchain.sh
   ```

   - The script checks SDK 8, dotnet-ef 8 and that no project resolves EF Core or Npgsql 9.x.
   - `WARN` lines are machine tools that CI does not need and can be ignored. Fix any `FAIL` line before continuing.

   ![toolchain](/images/5-Workshop/5.3-Prepare/toolchain-green.png)

4. Package both Lambda bundles into `artifacts/` at the repository root:

   ```bash
   dotnet lambda package --project-location src/backend/src/RoomLedger.Functions -c Release -o artifacts/functions.zip --function-architecture arm64
   dotnet lambda package --project-location src/backend/src/RoomLedger.Api -c Release -o artifacts/api.zip --function-architecture arm64
   ls -h artifacts/
   ```

   ![lambda bundles](/assets/4.3-lambda_bundles.png)

5. Run the infrastructure unit tests. They check the generated templates (VPC without NAT, endpoints, RDS, Object Lock, KMS, WAF, IAM permissions...):

   ```bash
   dotnet test src/infra/RoomLedger.Cdk.Tests
   ```

   ![infra tests](/assets/4.3-infra_test.png)

You now have both Lambda packages and a passing infrastructure test suite.

### 5.3.2 Bootstrap CDK and create the OIDC provider

#### Bootstrap CDK

Bootstrapping creates the **CDKToolkit** stack: a bucket for assets (Lambda packages, templates) and the IAM roles CDK uses to deploy. Do it once per account and region.

1. Save the account number in a variable:

```bash
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
```

1. Bootstrap the Sydney region:

```bash
cdk bootstrap aws://$ACCOUNT_ID/ap-southeast-2
```

1. Check that the **CDKToolkit** stack is `CREATE_COMPLETE`:

```bash
aws cloudformation describe-stacks --stack-name CDKToolkit --query "Stacks[0].StackStatus"
```

![CDKToolkit](/assets/4.3-cdkToolkit.png)

#### Create the GitHub OIDC provider

`SecurityStack` creates the role `roomledger-prod-github-deploy`, which GitHub Actions assumes through OIDC, and only for tokens from the `main` branch of the repository. Each account has only **one** provider for `token.actions.githubusercontent.com`.

1. Check whether the account already has the provider:

   ```bash
   aws iam list-open-id-connect-providers
   ```

2. If no ARN ends with `oidc-provider/token.actions.githubusercontent.com`, create it:

   ```bash
   aws iam create-open-id-connect-provider \
     --url https://token.actions.githubusercontent.com \
     --client-id-list sts.amazonaws.com
   ```

- If the provider already exists (created for another stage), skip this step. Creating it twice fails.

#### Synthesize stage prod

1. Go to the CDK folder and set a temporary web origin (the real one is the CloudFront domain, known after 5.4.5):

   ```bash
   cd src/infra/RoomLedger.Cdk
   export WEB_ORIGIN=https://<temporary origin>
   ```

2. List the stacks of stage `prod`:

   ```bash
   cdk list -c stage=prod -c webOrigin=$WEB_ORIGIN
   ```

   - You should see 10 stacks: `roomledger-prod-network`, `-security`, `-data`, `-storage`, `-auth`, `-api`, `-observability`, `-workflow`, `-ai` and `-edge`.

   ![CDK Stacks](/assets/4.3-cdkStacks.png)

3. Synthesize the templates to check for errors:

   ```bash
   cdk synth -c stage=prod -c webOrigin=$WEB_ORIGIN > /dev/null && echo "synth OK"
   ```

   - `Không tìm thấy gói Lambda` (Lambda package not found): go back to 5.3.1 and package the Lambdas.
   - `Stage 'prod' cần origin cụ thể cho CORS` (stage prod needs a specific CORS origin): `webOrigin` is missing or wrong.

The account is ready to deploy.
