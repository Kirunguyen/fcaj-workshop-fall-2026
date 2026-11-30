---
title : "Dọn dẹp tài nguyên"
date : 2026-11-29
weight : 6
chapter : false
pre : " <b> 5.6. </b> "
---

Xoá mọi thứ ngay khi làm xong, nếu không RDS và Cognito Interface endpoint vẫn tính tiền theo từng giờ. Chạy các bước theo thứ tự trong PowerShell, tại **src\infra\RoomLedger.Cdk**, với cùng **$STAGE** và **$CTX** như ở 5.4.

```powershell
$env:AWS_REGION = "ap-southeast-2"
$env:JSII_SILENCE_WARNING_UNTESTED_NODE_VERSION = "1"
$ACCOUNT_ID = aws sts get-caller-identity --query Account --output text
```

#### 5.6.1 Làm rỗng các bucket

Các bucket web, incoming, derived và outbox có bật versioning, và CloudFormation không xoá được bucket còn object (**DELETE_FAILED: The bucket you tried to delete is not empty**). Phải làm rỗng chúng trước. Hàm dưới xoá mọi version và delete marker; **--bypass-governance-retention** chỉ cần cho bucket evidence ở bước 3, với các bucket khác thì bị bỏ qua:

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

Bucket trail-logs ở **dev** tự làm rỗng khi xoá stack (**AutoDeleteObjects**).

#### 5.6.2 Xoá các stack

Xoá các stack theo thứ tự ngược lúc deploy (stack sau phụ thuộc stack trước):

```powershell
foreach ($s in "edge","ai","workflow","observability","api","auth","storage","data","security","network") {
  cdk destroy "roomledger-$STAGE-$s" @CTX --force --exclusively
}
aws cloudformation list-stacks --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE DELETE_FAILED --query "StackSummaries[?starts_with(StackName,'roomledger-$STAGE')].StackName" --output text
```

Lệnh cuối không được in ra gì. Xoá stack **data** (RDS) lâu nhất, khoảng 10–20 phút. Nếu một stack vẫn kết thúc ở **DELETE_FAILED**, xem lý do trong **CloudFormation → Events**, sửa (với bucket: chạy **Clear-VersionedBucket** cho bucket đó) rồi chạy lại **cdk destroy** cho stack đó.

#### 5.6.3 Xoá những gì stack giữ lại

Một số tài nguyên được giữ lại có chủ đích để không bao giờ lỡ tay mất bằng chứng (**RETAIN**):

| Tài nguyên | **dev** | **prod** |
|---|---|---|
| Bucket evidence (Object Lock) và khoá KMS của nó | giữ lại | giữ lại |
| Bucket incoming, outbox, derived, web, trail-logs | xoá theo stack | giữ lại |
| Cognito user pool | xoá | giữ lại |
| RDS | xoá | giữ snapshot cuối |

Làm rỗng và xoá bucket evidence bằng hàm ở bước 1. Object Lock ở chế độ **GOVERNANCE**, vì vậy hàm có truyền **--bypass-governance-retention**:

```powershell
Remove-VersionedBucket "roomledger-$STAGE-evidence-$ACCOUNT_ID"
```

Với **prod**, chạy **Remove-VersionedBucket** cho cả các bucket được giữ lại khác, xoá hai user pool (**aws cognito-idp delete-user-pool --user-pool-id &lt;id&gt;**) và snapshot RDS cuối (**aws rds delete-db-snapshot --db-snapshot-identifier &lt;tên&gt;**).

Đặt lịch xoá khoá KMS của bucket evidence (AWS chờ ít nhất 7 ngày, trong thời gian chờ khoá không tính tiền):

```powershell
$KEY_ID = aws kms list-aliases --query "Aliases[?contains(AliasName,'roomledger-$STAGE')].TargetKeyId | [0]" --output text
aws kms schedule-key-deletion --key-id $KEY_ID --pending-window-in-days 7
```

Khoá có alias **alias/roomledger-&lt;stage&gt;-evidence** (mô tả "RoomLedger evidence bucket encryption key").

#### 5.6.4 Xoá log group còn sót

Lambda có thể tạo lại log group của nó sau khi stack đã bị xoá:

```powershell
$groups = aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/roomledger-$STAGE" --query "logGroups[].logGroupName" --output json | ConvertFrom-Json
foreach ($g in $groups) { aws logs delete-log-group --log-group-name $g }
```

#### 5.6.5 Tuỳ chọn: xoá phần dùng chung

Chỉ làm khi không deploy RoomLedger lại trong tài khoản và region này nữa:

```powershell
# SES email identity tạo ở 5.2
aws sesv2 list-email-identities --query "EmailIdentities[].IdentityName" --output text
aws sesv2 delete-email-identity --email-identity <email>

# GitHub OIDC provider tạo ở 5.3.2
aws iam delete-open-id-connect-provider --open-id-connect-provider-arn "arn:aws:iam::$($ACCOUNT_ID):oidc-provider/token.actions.githubusercontent.com"

# CDK bootstrap (làm rỗng bucket asset có versioning trước)
Remove-VersionedBucket "cdk-hnb659fds-assets-$ACCOUNT_ID-ap-southeast-2"
aws cloudformation delete-stack --stack-name CDKToolkit
aws cloudformation wait stack-delete-complete --stack-name CDKToolkit
```

Đóng luôn các case Support Bedrock hoặc SES ở 5.1 nếu vẫn còn mở.

#### 5.6.6 Kiểm tra không còn gì

```powershell
aws cloudformation list-stacks --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE DELETE_FAILED --query "StackSummaries[?starts_with(StackName,'roomledger')].StackName" --output text
aws s3api list-buckets --query "Buckets[?starts_with(Name,'roomledger-$STAGE')].Name" --output text
aws rds describe-db-instances --query "DBInstances[?starts_with(DBInstanceIdentifier,'roomledger')].DBInstanceIdentifier" --output text
aws ec2 describe-vpc-endpoints --filters "Name=tag:aws:cloudformation:stack-name,Values=roomledger-$STAGE-network" --query "VpcEndpoints[].VpcEndpointId" --output text
```

Cả bốn lệnh không được in ra gì. Một ngày sau, xem **Billing → Cost Explorer**: chi phí mỗi ngày phải giảm gần về 0.
