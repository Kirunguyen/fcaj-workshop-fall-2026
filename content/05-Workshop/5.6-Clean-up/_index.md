---
title : "Clean up"
date : 2026-11-29
weight : 6
chapter : false
pre : " <b> 5.6. </b> "
---

Delete everything as soon as you finish, otherwise RDS and the Cognito Interface endpoint keep costing money every hour. Run the steps in order in PowerShell, in **src\infra\RoomLedger.Cdk**, with the same **$STAGE** and **$CTX** as in 5.4.

```powershell
$env:AWS_REGION = "ap-southeast-2"
$env:JSII_SILENCE_WARNING_UNTESTED_NODE_VERSION = "1"
$ACCOUNT_ID = aws sts get-caller-identity --query Account --output text
```

#### 5.6.1 Empty the buckets

The web, incoming, derived and outbox buckets are versioned and CloudFormation cannot delete a bucket that still has objects (**DELETE_FAILED: The bucket you tried to delete is not empty**). Empty them first. The function deletes every version and delete marker; **--bypass-governance-retention** is only needed for the evidence bucket in step 3 and is ignored on the others:

```powershell
function Clear-VersionedBucket($Bucket) {
  do {
    $page = aws s3api list-object-versions --bucket $Bucket --max-items 500 --output json | ConvertFrom-Json
    $objects = @($page.Versions) + @($page.DeleteMarkers) | Where-Object { $_ } | ForEach-Object { @{ Key = $_.Key; VersionId = $_.VersionId } }
    if ($objects.Count -gt 0) {
      [IO.File]::WriteAllText("$PWD\delete.json", (@{ Objects = $objects; Quiet = $true } | ConvertTo-Json -Depth 4 -Compress))
      aws s3api delete-objects --bucket $Bucket --delete file://delete.json --bypass-governance-retention | Out-Null
    }
  } while ($objects.Count -gt 0)
  Remove-Item delete.json -ErrorAction SilentlyContinue
}
function Remove-VersionedBucket($Bucket) { Clear-VersionedBucket $Bucket; aws s3api delete-bucket --bucket $Bucket }

foreach ($b in "web","incoming","derived","outbox") { Clear-VersionedBucket "roomledger-$STAGE-$b-$ACCOUNT_ID" }
```

The trail-logs bucket empties itself in **dev** (**AutoDeleteObjects**).

#### 5.6.2 Destroy the stacks

Destroy the stacks in reverse order of the deployment (each one depends on the ones before it):

```powershell
foreach ($s in "edge","ai","workflow","observability","api","auth","storage","data","security","network") {
  cdk destroy "roomledger-$STAGE-$s" @CTX --force --exclusively
}
aws cloudformation list-stacks --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE DELETE_FAILED --query "StackSummaries[?starts_with(StackName,'roomledger-$STAGE')].StackName" --output text
```

The last command must print nothing. Deleting **data** (RDS) takes the longest, about 10–20 minutes. If a stack still ends in **DELETE_FAILED**, read the reason in **CloudFormation → Events**, fix it (for a bucket: run **Clear-VersionedBucket** on it) and run **cdk destroy** for that stack again.

#### 5.6.3 Delete what the stacks keep

Some resources are kept on purpose so evidence is never lost by accident (**RETAIN**):

| Resource | **dev** | **prod** |
|---|---|---|
| Evidence bucket (Object Lock) and its KMS key | kept | kept |
| incoming, outbox, derived, web, trail-logs buckets | deleted with the stack | kept |
| Cognito user pools | deleted | kept |
| RDS | deleted | final snapshot kept |

Empty and delete the evidence bucket with the function from step 1. Object Lock is in **GOVERNANCE** mode, which is why the function passes **--bypass-governance-retention**:

```powershell
Remove-VersionedBucket "roomledger-$STAGE-evidence-$ACCOUNT_ID"
```

For **prod**, run **Remove-VersionedBucket** for the other kept buckets as well, delete the two user pools (**aws cognito-idp delete-user-pool --user-pool-id &lt;id&gt;**) and the RDS final snapshot (**aws rds delete-db-snapshot --db-snapshot-identifier &lt;name&gt;**).

Schedule the deletion of the evidence KMS key (AWS waits at least 7 days, the key costs nothing while pending):

```powershell
$KEY_ID = aws kms list-aliases --query "Aliases[?contains(AliasName,'roomledger-$STAGE')].TargetKeyId | [0]" --output text
aws kms schedule-key-deletion --key-id $KEY_ID --pending-window-in-days 7
```

The key has the alias **alias/roomledger-&lt;stage&gt;-evidence** (description "RoomLedger evidence bucket encryption key").

#### 5.6.4 Delete leftover log groups

Lambdas can create their log group again after the stack is gone:

```powershell
$groups = aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/roomledger-$STAGE" --query "logGroups[].logGroupName" --output json | ConvertFrom-Json
foreach ($g in $groups) { aws logs delete-log-group --log-group-name $g }
```

#### 5.6.5 Optional: remove the shared setup

Only if you will not deploy RoomLedger again in this account and region:

```powershell
# SES email identities created in 5.2
aws sesv2 list-email-identities --query "EmailIdentities[].IdentityName" --output text
aws sesv2 delete-email-identity --email-identity <email>

# GitHub OIDC provider created in 5.3.2
aws iam delete-open-id-connect-provider --open-id-connect-provider-arn "arn:aws:iam::$($ACCOUNT_ID):oidc-provider/token.actions.githubusercontent.com"

# CDK bootstrap (empty its versioned assets bucket first)
Remove-VersionedBucket "cdk-hnb659fds-assets-$ACCOUNT_ID-ap-southeast-2"
aws cloudformation delete-stack --stack-name CDKToolkit
aws cloudformation wait stack-delete-complete --stack-name CDKToolkit
```

Also cancel the Bedrock or SES Support cases from 5.1 if they are still open.

#### 5.6.6 Check that nothing is left

```powershell
aws cloudformation list-stacks --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE DELETE_FAILED --query "StackSummaries[?starts_with(StackName,'roomledger')].StackName" --output text
aws s3api list-buckets --query "Buckets[?starts_with(Name,'roomledger-$STAGE')].Name" --output text
aws rds describe-db-instances --query "DBInstances[?starts_with(DBInstanceIdentifier,'roomledger')].DBInstanceIdentifier" --output text
aws ec2 describe-vpc-endpoints --filters "Name=tag:aws:cloudformation:stack-name,Values=roomledger-$STAGE-network" --query "VpcEndpoints[].VpcEndpointId" --output text
```

All four commands must print nothing. Check **Billing → Cost Explorer** a day later: the daily cost should drop to almost zero.
