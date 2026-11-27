---
title: "4.6 Cleanup"
weight: 6
---

Congratulations on completing this workshop! In this workshop you:

- Deployed the RoomLedger production infrastructure with AWS CDK: VPC without NAT, S3 Gateway and Cognito Interface endpoints, S3 outbox, RDS Multi-AZ, S3 Object Lock with a KMS key, Cognito, API Gateway with WAF, CloudFront, EventBridge, SQS, Step Functions, Bedrock and Lambda, plus CloudTrail, GuardDuty and a budget.
- Ran the database migration through a Lambda inside the VPC.
- Tested the API, the event flow and Object Lock, and monitored with CloudWatch.

The Cognito Interface endpoint, RDS Multi-AZ, WAF and GuardDuty are billed continuously, so clean up as soon as you no longer need the environment.

#### Clean up

In stage `prod`, some resources are **retained** when stacks are deleted to avoid data loss: all four S3 buckets, the web bucket, the CloudTrail `trail-logs` bucket, the evidence KMS key, both Cognito user pools, the Workflow and Ai log groups (including the `read-meter` state machine log group) and the final RDS snapshot. The steps below remove those too. The CloudTrail trail, the GuardDuty detector created by the stack, the budget and its SNS topic, the WAF Web ACL, the CloudFront distribution and the Parameter Store parameters are deleted together with their stacks.

1. Set the variables (run from `src/infra/RoomLedger.Cdk`; keep both Lambda packages in `artifacts/` because `cdk destroy` needs to synthesize):

```bash
export AWS_REGION=ap-southeast-2
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export CTX="-c stage=prod -c webOrigin=<CloudFront domain from 5.4.5>"
export EVIDENCE_KEY_ID=$(aws kms describe-key --key-id alias/roomledger-prod-evidence --query KeyMetadata.KeyId --output text)
```

- Note the key ID before the stacks are deleted; you need it in step 6.

1. Turn off RDS deletion protection:

```bash
aws rds modify-db-instance --db-instance-identifier roomledger-prod \
  --no-deletion-protection --apply-immediately
```

1. Delete the stacks in reverse deployment order:

```bash
cdk destroy roomledger-prod-edge roomledger-prod-ai roomledger-prod-workflow \
  roomledger-prod-observability roomledger-prod-api roomledger-prod-auth \
  roomledger-prod-storage roomledger-prod-data roomledger-prod-security \
  roomledger-prod-network $CTX --force
```

- The edge stack goes first: CloudFront has to disable the distribution before deleting it, which can take several minutes.
- The ai stack removes the state machine, its Lambdas, the `ai-dlq` queue and the Parameter Store parameters (`/roomledger/prod/ai/...`). The security stack removes the trail, the GuardDuty detector (if the stack created it) and the budget.
- The network stack can take 20–40 minutes to delete while AWS removes the Lambda network interfaces from the subnets.

![delete stack](/images/5-Workshop/5.6-Cleanup/delete-stacks.png)

1. Empty and delete the incoming, outbox, derived, web and trail-logs buckets (none of them is versioned):

```bash
for b in roomledger-prod-incoming-$ACCOUNT_ID roomledger-prod-outbox-$ACCOUNT_ID roomledger-prod-derived-$ACCOUNT_ID \
  roomledger-prod-web-$ACCOUNT_ID roomledger-prod-trail-logs-$ACCOUNT_ID; do
  aws s3 rm s3://$b --recursive && aws s3api delete-bucket --bucket $b
done
```

1. Empty the evidence bucket. It is versioned with Object Lock in Governance mode, so every version must be deleted with the bypass flag (requires `s3:BypassGovernanceRetention`). Repeat until the bucket is empty:

```bash
export EVIDENCE=roomledger-prod-evidence-$ACCOUNT_ID
while true; do
  aws s3api list-object-versions --bucket $EVIDENCE --max-items 500 --output json \
    | jq '{Objects: ([.Versions[]?, .DeleteMarkers[]?] | map({Key, VersionId}))}' > del.json
  [ "$(jq '.Objects | length' del.json)" -eq 0 ] && break
  aws s3api delete-objects --bucket $EVIDENCE --delete file://del.json --bypass-governance-retention
done
aws s3api delete-bucket --bucket $EVIDENCE
```

![delete s3](/images/5-Workshop/5.6-Cleanup/delete-buckets.png)

1. Schedule the deletion of the evidence KMS key. The key is retained when the stack is deleted and the evidence bucket is now gone. The minimum waiting period is 7 days, during which you can still cancel; the key is billed until it is deleted. Delete the alias too if it is still there:

```bash
aws kms schedule-key-deletion --key-id $EVIDENCE_KEY_ID --pending-window-in-days 7
aws kms delete-alias --alias-name alias/roomledger-prod-evidence
```

1. Delete both Cognito user pools:

```bash
for name in roomledger-prod-users roomledger-prod-admins; do
  id=$(aws cognito-idp list-user-pools --max-results 60 --query "UserPools[?Name=='$name'].Id" --output text)
  [ -n "$id" ] && aws cognito-idp delete-user-pool --user-pool-id $id
done
```

1. Delete the final RDS snapshot:

```bash
aws rds describe-db-snapshots --db-instance-identifier roomledger-prod --snapshot-type manual \
  --query "DBSnapshots[].DBSnapshotIdentifier" --output text
aws rds delete-db-snapshot --db-snapshot-identifier <snapshot name from above>
```

1. Delete the remaining Lambda and state machine log groups:

```bash
for g in $(aws logs describe-log-groups --log-group-name-prefix /aws/lambda/roomledger-prod- \
  --query "logGroups[].logGroupName" --output text) \
  $(aws logs describe-log-groups --log-group-name-prefix /aws/vendedlogs/states/roomledger-prod- \
  --query "logGroups[].logGroupName" --output text); do
  aws logs delete-log-group --log-group-name $g
done
```

 1. If the GuardDuty detector still exists (for example because you used `createGuardDutyDetector=false` and own it yourself), delete it only if nothing else in the account needs it:

```bash
aws guardduty list-detectors
aws guardduty delete-detector --detector-id <detector id>
```

 1. Delete the SES identities you verified in 5.2:

```bash
aws sesv2 delete-email-identity --email-identity <sender address> --region ap-southeast-2
aws sesv2 delete-email-identity --email-identity <test recipient address> --region ap-southeast-2
```

 1. Check that the database secret was deleted with the stack; if it is still there, delete it immediately instead of waiting 7 days:

```bash
aws secretsmanager list-secrets --query "SecretList[?contains(Name,'roomledger')].Name"
aws secretsmanager delete-secret --secret-id <secret name> --force-delete-without-recovery
```

 1. Only if no other stage in the account still uses them:

- Delete the GitHub OIDC provider:

```bash
aws iam delete-open-id-connect-provider \
  --open-id-connect-provider-arn arn:aws:iam::$ACCOUNT_ID:oidc-provider/token.actions.githubusercontent.com
```

- Delete the **CDKToolkit** stack in the CloudFormation console (empty the `cdk-hnb659fds-assets-...` bucket first).

 1. Final check: no resources tagged `Stage=prod` should remain (the KMS key stays in the `PendingDeletion` state until the waiting period ends):

```bash
aws resourcegroupstaggingapi get-resources --tag-filters Key=Stage,Values=prod \
  --query "ResourceTagMappingList[].ResourceARN"
```

 1. One day later, open **Cost Explorer** and filter by service to confirm that VPC, RDS, WAF, KMS, CloudTrail and GuardDuty costs are back to 0. The production environment in this workshop is estimated at about 80.62 USD per month in the AWS Pricing Calculator, and WAF Regional, KMS, CloudTrail and GuardDuty are billed in that estimate.
