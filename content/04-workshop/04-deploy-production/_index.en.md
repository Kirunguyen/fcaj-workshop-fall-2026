---
title: "4.4 Deploy production"
weight: 4
---

#### Deployment order

The stacks reference each other's outputs (VPC, security group, database, buckets, user pools), so they are deployed in dependency order:

1. **Network** and **Security** - VPC, endpoints, GitHub OIDC role.
2. **Data** - RDS and the migrate Lambda, then the database migration.
3. **Storage**, **Auth** and **Api** - buckets, user pools, API Gateway and the API Lambda.
4. **Observability**, **Workflow** and **Ai** - alarms, dashboard, the photo-processing flow and AI meter reading.
5. **Edge** - the web bucket and CloudFront, then the frontend upload.

Run every command in this section from `src/infra/RoomLedger.Cdk`, with these variables:

```bash
export AWS_REGION=ap-southeast-2
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export WEB_ORIGIN=https://<temporary origin>   # becomes the CloudFront domain in 5.4.5
export BUDGET_EMAIL=<your email>
export SES_SENDER=<verified sender address>    # optional, see 5.2; remove the sesSender part of CTX to skip notify
export CTX="-c stage=prod -c webOrigin=$WEB_ORIGIN -c budgetAlertEmail=$BUDGET_EMAIL -c monthlyBudgetUsd=100 -c sesSender=$SES_SENDER"
out() { aws cloudformation describe-stacks --stack-name $1 --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue" --output text; }
```

- `monthlyBudgetUsd` is the monthly budget in USD (100 is the default in the code).
- If the account already has a GuardDuty detector (check with `aws guardduty list-detectors`), add `-c createGuardDutyDetector=false` to `CTX`, because an account and region can only have one detector.
- Keep the same `CTX` for every command. If you leave out `budgetAlertEmail` or `sesSender` in a later deploy, the email subscription or the `notify` Lambda is removed.

All stacks are in ap-southeast-2, so `cdk deploy --all $CTX` would deploy all 10 stacks in dependency order. The steps below deploy them by name so you can check each layer.

#### Content

- [5.4.1 Deploy Network and Security](#541-deploy-network-and-security)
- [5.4.2 Deploy Data and run the migration](#542-deploy-data-and-run-the-migration)
- [5.4.3 Deploy Storage, Auth and Api](#543-deploy-storage-auth-and-api)
- [5.4.4 Deploy Observability, Workflow and Ai](#544-deploy-observability-workflow-and-ai)
- [5.4.5 Deploy Edge and upload the frontend](#545-deploy-edge-and-upload-the-frontend)

### 5.4.1 Deploy Network and Security

#### Deploy the stacks

1. Deploy both stacks:

```bash
cdk deploy roomledger-prod-network roomledger-prod-security $CTX
```

1. CDK lists the IAM, security group and security service changes. Type **y** to confirm. This takes about 5 minutes.
2. If you passed `budgetAlertEmail`, open the **AWS Notifications** email and confirm the subscription to the budget topic.

![deploy network](/images/5-Workshop/5.4-Deploy-prod/deploy-network.png)

#### Check the VPC and endpoints

1. Get the VPC ID from the stack output:

```bash
export VPC_ID=$(aws cloudformation describe-stacks --stack-name roomledger-prod-network \
  --query "Stacks[0].Outputs[?OutputKey=='VpcId'].OutputValue" --output text)
```

1. Check that the VPC has no NAT Gateway and no Internet Gateway (both commands must return an empty list):

```bash
aws ec2 describe-nat-gateways --filter Name=vpc-id,Values=$VPC_ID --query "NatGateways[].NatGatewayId"
aws ec2 describe-internet-gateways --filters Name=attachment.vpc-id,Values=$VPC_ID --query "InternetGateways[].InternetGatewayId"
```

1. List the VPC endpoints:

```bash
aws ec2 describe-vpc-endpoints --filters Name=vpc-id,Values=$VPC_ID \
  --query "VpcEndpoints[].{Service:ServiceName,Type:VpcEndpointType,Subnets:length(SubnetIds)}" --output table
```

- You should see **2 endpoints**:
  - `com.amazonaws.ap-southeast-2.s3` - Gateway
  - `com.amazonaws.ap-southeast-2.cognito-idp` - Interface, 2 subnets
- There must be no `events` or `secretsmanager` endpoint: events go through the S3 outbox, and Lambdas sign in to RDS with IAM authentication.
- The Cognito endpoint's security group only accepts HTTPS (443) from `roomledger-prod-lambda-sg`, not from the whole VPC CIDR.

![endpoints](/images/5-Workshop/5.4-Deploy-prod/vpc-endpoints.png)

#### Check the GitHub OIDC role

```bash
aws iam get-role --role-name roomledger-prod-github-deploy \
  --query "Role.AssumeRolePolicyDocument.Statement[0].Condition"
```

- The `sub` condition must be `repo:TuanRus/RoomLedger:ref:refs/heads/main`. The role can only assume the three CDK bootstrap roles (deploy, file-publishing, lookup).

#### Check CloudTrail, GuardDuty and the budget

1. The trail must be logging, with S3 data events on the evidence bucket:

```bash
aws cloudtrail get-trail-status --name roomledger-prod-trail --query "IsLogging"
aws cloudtrail get-event-selectors --trail-name roomledger-prod-trail
```

- Expected: `true`, and a data resource of type `AWS::S3::Object` for the evidence bucket (read and write events). Log files go to the `roomledger-prod-trail-logs-<account number>` bucket and expire after 90 days.

1. GuardDuty must have a detector with S3 data events enabled:

```bash
aws guardduty list-detectors
aws guardduty get-detector --detector-id <detector id from above> --query "Features[?Name=='S3_DATA_EVENTS']"
```

- Expected: `Status: ENABLED`. If you used `createGuardDutyDetector=false`, turn on S3 Protection on the existing detector yourself.

1. The monthly budget:

```bash
aws budgets describe-budgets --account-id $ACCOUNT_ID \
  --query "Budgets[].{Name:BudgetName,Limit:BudgetLimit.Amount,Unit:BudgetLimit.Unit,Period:TimeUnit}"
```

- Expected: `roomledger-prod-monthly`, `100`, `USD`, `MONTHLY`. It sends alerts to the SNS topic `roomledger-prod-budget-alerts` when actual cost reaches 20%, 50% and 80%, and when the forecast exceeds 100%.

### 5.4.2 Deploy Data and run the migration

#### Deploy RDS

1. Deploy the Data stack:

```bash
cdk deploy roomledger-prod-data $CTX
```

- RDS Multi-AZ takes about 20–30 minutes. Wait for the command to finish before continuing, because Auth and Api depend on this stack.

1. Check the database configuration:

```bash
aws rds describe-db-instances --db-instance-identifier roomledger-prod \
  --query "DBInstances[0].{Class:DBInstanceClass,MultiAZ:MultiAZ,Storage:AllocatedStorage,IamAuth:IAMDatabaseAuthenticationEnabled,Public:PubliclyAccessible,Encrypted:StorageEncrypted,DeletionProtection:DeletionProtection}"
```

- Expected: `db.t4g.micro`, `MultiAZ: true`, `Storage: 20`, `IamAuth: true`, `Public: false`, `Encrypted: true`, `DeletionProtection: true`.

![rds](/images/5-Workshop/5.4-Deploy-prod/rds-multi-az.png)

#### Run the migration

The database starts empty. The `roomledger-prod-migrate` Lambda (inside the VPC) signs in as the user `roomledger_migrator` with an RDS IAM token, runs the idempotent EF Core migration script, then grants minimal rights to the user `roomledger_app` that the other Lambdas sign in as with an IAM token. It only runs at deploy time.

On the **first run on a new database**, the two IAM login users `roomledger_migrator` and `roomledger_app` do not exist yet. The payload must then also contain `BootstrapPassword`: the RDS master password, which is stored in the Secrets Manager secret from the output `DbSecretArn` of the data stack. The Lambda uses it once to create both users, and does not store it, log it or have permission to read the secret (the Lambda has no Secrets Manager endpoint). Later runs send only `Sql`.

1. From the repository root, generate the idempotent migration script (the same step as CI in `.github/workflows/backend.yml`):

```bash
cd ../../..   # back to the repository root
ROOMLEDGER_DB="Host=localhost;Database=design;Username=postgres;Password=postgres" \
dotnet ef migrations script --idempotent --no-transactions \
  --project src/backend/src/RoomLedger.Infrastructure \
  --startup-project src/backend/src/RoomLedger.Infrastructure \
  -o migrate.sql
```

- The connection string is only used at design time; the command does not connect to a database.
- `--no-transactions` is required: the migrate Lambda opens one transaction for the whole script and the grant step.

1. **First run on a new database**: read the master password from the secret (`DbSecretArn`) and put it in the payload together with the SQL:

```bash
export DB_SECRET_ARN=$(out roomledger-prod-data DbSecretArn)
export DB_MASTER_PASSWORD=$(aws secretsmanager get-secret-value --secret-id $DB_SECRET_ARN \
  --query SecretString --output text | jq -r .password)
jq -Rs --arg pw "$DB_MASTER_PASSWORD" '{Sql: ., BootstrapPassword: $pw}' migrate.sql > migrate-payload.json
aws lambda invoke --function-name roomledger-prod-migrate \
  --cli-binary-format raw-in-base64-out --cli-read-timeout 180 \
  --payload file://migrate-payload.json migrate-out.json
cat migrate-out.json
```

- **Later runs** (the users already exist) need only the SQL:

```bash
jq -Rs '{Sql: .}' migrate.sql > migrate-payload.json
aws lambda invoke --function-name roomledger-prod-migrate \
  --cli-binary-format raw-in-base64-out --cli-read-timeout 180 \
  --payload file://migrate-payload.json migrate-out.json
cat migrate-out.json
```

- Expected: `"OK"`. The script is idempotent, so running it again is safe.

1. Delete the payload file and the password variable, because the first-run payload contains the master password:

```bash
rm -f migrate-payload.json migrate-out.json
unset DB_MASTER_PASSWORD
```

1. If it fails, read the Lambda log:

```bash
aws logs tail /aws/lambda/roomledger-prod-migrate --since 10m
```

- `password authentication failed` or `PAM authentication failed` for `roomledger_migrator`: the first run was sent without `BootstrapPassword`, so the users were never created (repeat the first-run payload), or the Lambda role is missing `rds-db:connect` for the database user.
- SQL error: the script was generated from a different branch than the deployed code; regenerate it from the right branch.

1. Go back to the CDK folder:

```bash
cd src/infra/RoomLedger.Cdk
```

### 5.4.3 Deploy Storage, Auth and Api

#### Deploy the stacks

1. Deploy the three stacks:

```bash
cdk deploy roomledger-prod-storage roomledger-prod-auth roomledger-prod-api $CTX
```

1. Type **y** when CDK asks to confirm the IAM changes. The `api` and `post-confirmation` Lambdas are attached to the private subnets and `lambda-sg`. The storage stack also creates the KMS key for the evidence bucket, and the api stack creates the WAF Web ACL.

#### Check the S3 buckets

1. Set the four bucket names (`roomledger-prod-{name}-{account number}`):

```bash
export INCOMING=roomledger-prod-incoming-$ACCOUNT_ID
export OUTBOX=roomledger-prod-outbox-$ACCOUNT_ID
export DERIVED=roomledger-prod-derived-$ACCOUNT_ID
export EVIDENCE=roomledger-prod-evidence-$ACCOUNT_ID
```

1. Check Object Lock on the evidence bucket:

```bash
aws s3api get-object-lock-configuration --bucket $EVIDENCE
```

- Expected: `ObjectLockEnabled: Enabled`, default retention `GOVERNANCE` for 365 days.

1. Check the lifecycle rules:

```bash
aws s3api get-bucket-lifecycle-configuration --bucket $INCOMING
aws s3api get-bucket-lifecycle-configuration --bucket $OUTBOX
aws s3api get-bucket-lifecycle-configuration --bucket $EVIDENCE
```

- incoming: temporary photos are deleted after 7 days.
- outbox: event files are deleted after 7 days.
- evidence: rule `evidence-intelligent-tiering`, objects move to the **S3 Intelligent-Tiering** storage class (transition after 0 days), so storage cost follows how often a photo is accessed.

1. Check that the evidence bucket is encrypted with the customer managed KMS key and that the key is healthy:

```bash
aws s3api get-bucket-encryption --bucket $EVIDENCE \
  --query "ServerSideEncryptionConfiguration.Rules[0].{Algorithm:ApplyServerSideEncryptionByDefault.SSEAlgorithm,Key:ApplyServerSideEncryptionByDefault.KMSMasterKeyID,BucketKey:BucketKeyEnabled}"
aws kms describe-key --key-id alias/roomledger-prod-evidence \
  --query "KeyMetadata.{State:KeyState,Manager:KeyManager,Spec:KeySpec}"
aws kms get-key-rotation-status --key-id alias/roomledger-prod-evidence
```

- Expected: `aws:kms` with the key ARN and `BucketKey: true`; key `Enabled`, `CUSTOMER`; `KeyRotationEnabled: true`. The key policy only lets account principals use the key through S3 in this region.

1. Check that all four buckets block public access:

```bash
for b in $INCOMING $OUTBOX $DERIVED $EVIDENCE; do aws s3api get-public-access-block --bucket $b --query "PublicAccessBlockConfiguration"; done
```

![object lock](/images/5-Workshop/5.4-Deploy-prod/evidence-object-lock.png)

#### Check Cognito and the API

1. Get the user pool, app client and API URL:

```bash
export USERS_POOL=$(out roomledger-prod-auth UsersPoolId)
export USERS_CLIENT=$(out roomledger-prod-auth UsersClientId)
export ADMINS_POOL=$(out roomledger-prod-auth AdminsPoolId)
export API_URL=$(out roomledger-prod-api ApiUrl)
echo $API_URL
```

1. Check that the admin pool requires MFA and disables self sign-up:

```bash
aws cognito-idp describe-user-pool --user-pool-id $ADMINS_POOL \
  --query "UserPool.{Mfa:MfaConfiguration,AdminOnly:AdminCreateUserConfig.AllowAdminCreateUserOnly}"
```

- Expected: `Mfa: ON`, `AdminOnly: true`.

1. Check that the WAF Web ACL is attached to the API stage and has 5 rules:

```bash
export API_ID=$(echo $API_URL | cut -d/ -f3 | cut -d. -f1)
aws wafv2 get-web-acl-for-resource \
  --resource-arn arn:aws:apigateway:$AWS_REGION::/restapis/$API_ID/stages/prod \
  --query "WebACL.{Name:Name,Rules:Rules[].Name}"
```

- Expected: `roomledger-prod-api-waf` with `AWSManagedRulesCommonRuleSet`, `AWSManagedRulesKnownBadInputsRuleSet`, `AWSManagedRulesSQLiRuleSet`, `AWSManagedRulesAmazonIpReputationList` and `RateLimitPerIp` (blocks an IP above 2000 requests in 5 minutes). The default action is allow.

![cognito](/images/5-Workshop/5.4-Deploy-prod/cognito-user-pools.png)

1. Keep `USERS_POOL`, `USERS_CLIENT` and `API_URL`: the Angular frontend needs them, and section 5.5 uses them.

### 5.4.4 Deploy Observability, Workflow and Ai

#### Deploy the stacks

1. Deploy the three stacks. Observability comes first because the Workflow and Ai alarms send to the Observability SNS topic:

```bash
cdk deploy roomledger-prod-observability roomledger-prod-workflow roomledger-prod-ai $CTX
```

- The Ai stack needs the Auth stack (`notify` looks up users in the Cognito user pool) and always creates the state machine, the three Lambdas for reading meters, the Parameter Store parameters and the DLQ. With `sesSender` it also creates `notify` and its rule; `sesSender` without `webOrigin` makes `cdk synth` fail.

#### Subscribe to alarms

1. Get the ARN of the `roomledger-prod-alarms` topic and subscribe your email:

```bash
export ALARM_TOPIC=$(aws sns list-topics --query "Topics[?ends_with(TopicArn,':roomledger-prod-alarms')].TopicArn" --output text)
aws sns subscribe --topic-arn $ALARM_TOPIC --protocol email --notification-endpoint <your email>
```

1. Open the email from **AWS Notifications** and choose **Confirm subscription**.

![sns](/images/5-Workshop/5.4-Deploy-prod/sns-confirm.png)

#### Check the event flow

1. List the Workflow EventBridge rules:

```bash
aws events list-rules --query "Rules[?starts_with(Name,'roomledger-prod-workflow')].[Name,State]" --output table
```

- You should see 3 rules in state `ENABLED`:
  - New photo in the incoming bucket → `photo-ingest`.
  - `PhotoReceived` → SQS `photo-queue` → `photo-derive`.
  - `InspectionLocked` (from the outbox bucket) → `evidence-seal`, which seals the move-in record photos.

1. List the Ai EventBridge rules and the state machine:

```bash
aws events list-rules --query "Rules[?starts_with(Name,'roomledger-prod-ai')].[Name,State]" --output table
aws stepfunctions list-state-machines --query "stateMachines[?starts_with(name,'roomledger-prod')].[name,type]" --output table
```

- You should see the rule for new objects in the incoming bucket (→ state machine `roomledger-prod-read-meter`, type `STANDARD`), and, only if you passed `sesSender`, a second rule for business events in the outbox bucket (→ `notify`).
- The model ID and prompts are in Parameter Store (they can be edited in the console and take effect within 5 minutes):

```bash
aws ssm get-parameters-by-path --path /roomledger/prod/ai --recursive --query "Parameters[].Name"
aws ssm get-parameter --name /roomledger/prod/ai/model-id --query "Parameter.Value" --output text
```

- Expected: `/roomledger/prod/ai/model-id`, `/roomledger/prod/ai/prompt/readElectricMeter`, `/roomledger/prod/ai/prompt/readWaterMeter`, and the model ID `au.anthropic.claude-haiku-4-5-20251001-v1:0`.

1. Check the SQS queues:

```bash
aws sqs list-queues --queue-name-prefix roomledger-prod
```

- `roomledger-prod-photo-queue` - photo queue. A message that fails 3 times is moved to `roomledger-prod-workflow-dlq`. The same DLQ also receives events that EventBridge cannot deliver to the workflow Lambdas.
- `roomledger-prod-workflow-dlq` - undeliverable workflow events and failed photo messages, with an alarm when it has messages.
- `roomledger-prod-ai-dlq` - events that could not be delivered to the `read-meter` state machine or to `notify`, with an alarm when it has messages.

1. Check the CloudWatch alarms:

```bash
aws cloudwatch describe-alarms --alarm-name-prefix roomledger-prod \
  --query "length(MetricAlarms)"
aws cloudwatch describe-alarms --alarm-name-prefix roomledger-prod \
  --query "MetricAlarms[].[AlarmName,StateValue]" --output table
```

- You should see **16 alarms**; the full list is in 5.5.2.

![alarms](/images/5-Workshop/5.4-Deploy-prod/cloudwatch-alarms.png)

### 5.4.5 Deploy Edge and upload the frontend

#### Deploy the stack

1. Deploy the edge stack. It creates a private S3 web bucket (`roomledger-prod-web-<account number>`, public access blocked, TLS only) and a CloudFront distribution that reads it through Origin Access Control. `/api/*` goes to the API Gateway stage `prod` without caching; every other path is served from S3, and client-side routes of the Angular app (paths without a dot) return `index.html`:

```bash
cdk deploy roomledger-prod-edge $CTX
```

- CloudFront takes a few minutes to deploy.

1. Read the outputs:

```bash
export WEB_BUCKET=$(out roomledger-prod-edge WebBucketName)
export WEB_URL=$(out roomledger-prod-edge WebUrl)
echo $WEB_URL
```

- `WebBucketName` is the web bucket and `WebUrl` is `https://<id>.cloudfront.net`, the CloudFront domain of the web app.

#### Upload the frontend

1. Replace the `YOUR_...` placeholders in `src/frontend/roomledger-web/src/environments/environment.production.ts`: the API base URL is `/api/v1` because the web app and the API share the CloudFront domain, and the Cognito values come from the outputs in 5.4.3.
2. Build the Angular app and upload the result to the web bucket:

```bash
cd ../../frontend/roomledger-web
pnpm install --frozen-lockfile
pnpm run build --configuration production
aws s3 sync dist/roomledger-web/browser s3://$WEB_BUCKET --delete
cd ../../infra/RoomLedger.Cdk
```

- `dist/roomledger-web/browser` is the default output folder of the Angular build.

1. Check the site and the API through CloudFront:

```bash
curl -s -o /dev/null -w "%{http_code}\n" $WEB_URL/
curl -s $WEB_URL/api/v1/health
```

- Expected: `200`, and `{"success":true,"message":"ok"}` from the API through the `/api/*` route.

#### Switch the web origin to the CloudFront domain

`webOrigin` must be the CloudFront domain: the storage stack uses it for CORS on the incoming bucket (browser uploads), and the AI stack uses it for the links in emails. Update the variables and redeploy the two stacks:

```bash
export WEB_ORIGIN=$WEB_URL
export CTX="-c stage=prod -c webOrigin=$WEB_ORIGIN -c budgetAlertEmail=$BUDGET_EMAIL -c monthlyBudgetUsd=100 -c sesSender=$SES_SENDER"
cdk deploy roomledger-prod-storage roomledger-prod-ai $CTX
```

Use this new `CTX` for every later command, including the clean-up.

All production stacks are now deployed.
