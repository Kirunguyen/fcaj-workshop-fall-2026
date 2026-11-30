---
title : "Network và Security"
date : 2026-11-29
weight : 1
chapter : false
pre : " <b> 5.4.1 </b> "
---

#### 5.4.1.1 Deploy các stack

```powershell
cdk deploy roomledger-$STAGE-network roomledger-$STAGE-security @CTX --require-approval never
```

- **network**: VPC chỉ có private subnet (không NAT Gateway, không Internet Gateway), security group **lambda-sg**, S3 **Gateway** endpoint (miễn phí) và Cognito **Interface** endpoint (1 AZ với dev, 2 AZ với prod).
- **security**: CloudTrail kèm bucket log, GuardDuty bật S3 Protection, AWS Budgets, và role **roomledger-&lt;stage&gt;-github-deploy** để GitHub Actions assume qua OIDC.

Kết quả trên tài khoản nhóm (**dev**): network 80 giây, security 47 giây, mã thoát 0, tổng 2,7 phút.

![Deploy network và security](/images/5-Workshop/5.4.1.png)

<div align="center"><i>Hình 5.4.1.1: Deploy network và security</i></div>

#### 5.4.1.2 Kiểm tra kết quả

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

| Kiểm tra | Mong đợi (kết quả nhóm, **dev**) |
|---|---|
| VPC endpoint | **s3** Gateway và **cognito-idp** Interface ở 1 subnet, cả hai **available** |
| NAT Gateway / Internet Gateway | **0** / **0** |
| Điều kiện role GitHub | **sub = repo:TuanRus/RoomLedger:ref:refs/heads/develop** (prod là **main**) |
| CloudTrail **IsLogging** | **true** |
| GuardDuty | **ENABLED**, S3 Protection **ENABLED** |
| Budget | **roomledger-dev-monthly**, 100 USD |

Mở email **AWS Notification - Subscription Confirmation** gửi tới địa chỉ nhận cảnh báo budget và bấm **Confirm subscription**.
