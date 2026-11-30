---
title : "Network and Security"
date : 2026-11-29
weight : 1
chapter : false
pre : " <b> 5.4.1 </b> "
---

#### 5.4.1.1 Deploy the stacks

```powershell
cdk deploy roomledger-$STAGE-network roomledger-$STAGE-security @CTX --require-approval never
```

- **network**: VPC with private subnets only (no NAT Gateway, no Internet Gateway), security group **lambda-sg**, S3 **Gateway** endpoint (free) and Cognito **Interface** endpoint (1 AZ for dev, 2 AZ for prod).
- **security**: CloudTrail with its log bucket, GuardDuty with S3 Protection, AWS Budgets, and the role **roomledger-&lt;stage&gt;-github-deploy** that GitHub Actions assumes through OIDC.

Result in our account (**dev**): network 80 s, security 47 s, exit code 0, 2.7 minutes in total.

![Deploy network and security](/images/5-Workshop/5.4.1.png)

<div align="center"><i>Figure 5.4.1.1: Deploy network and security</i></div>

#### 5.4.1.2 Check the result

```powershell
$VPC = aws ec2 describe-vpcs --filters "Name=tag:Name,Values=*roomledger-$STAGE*" --query "Vpcs[0].VpcId" --output text
aws ec2 describe-vpc-endpoints --filters "Name=vpc-id,Values=$VPC" --query "VpcEndpoints[].[ServiceName,VpcEndpointType,length(SubnetIds),State]" --output table
aws ec2 describe-nat-gateways --filter "Name=vpc-id,Values=$VPC" "Name=state,Values=available" --query "length(NatGateways)"
aws ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$VPC" --query "length(InternetGateways)"
aws iam get-role --role-name roomledger-$STAGE-github-deploy --query "Role.AssumeRolePolicyDocument.Statement[0].Condition"
aws cloudtrail get-trail-status --name (aws cloudtrail describe-trails --query "trailList[0].Name" --output text) --query IsLogging
$DETECTOR = aws guardduty list-detectors --query "DetectorIds[0]" --output text
aws guardduty get-detector --detector-id $DETECTOR --query "{Status:Status,S3Protection:Features[?Name=='S3_DATA_EVENTS'].Status|[0]}" --output table
```

| Check | Expected (our result, **dev**) |
|---|---|
| VPC endpoints | **s3** Gateway and **cognito-idp** Interface in 1 subnet, both **available** |
| NAT Gateway / Internet Gateway | **0** / **0** |
| GitHub role condition | **sub = repo:TuanRus/RoomLedger:ref:refs/heads/develop** (**main** for prod) |
| CloudTrail **IsLogging** | **true** |
| GuardDuty | **ENABLED**, S3 Protection **ENABLED** |
| Budget | **roomledger-dev-monthly**, 100 USD |

Open the **AWS Notification - Subscription Confirmation** email sent to the budget address and click **Confirm subscription**.
