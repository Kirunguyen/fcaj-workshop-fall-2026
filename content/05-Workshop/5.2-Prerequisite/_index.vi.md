---
title : "Các bước chuẩn bị"
date : 2026-11-29
weight : 2
chapter : false
pre : " <b> 5.2. </b> "
---

Phần này kiểm tra máy của bạn và tài khoản AWS đã sẵn sàng **trước khi** deploy. Mọi lệnh ở đây chỉ đọc, không tạo tài nguyên. Lệnh viết cho **Windows PowerShell**, là shell dùng trong toàn bộ workshop.

#### Nội dung

- [Quyền IAM](#quyền-iam)
- [Cài công cụ](#cài-công-cụ)
- [Cấu hình AWS CLI](#cấu-hình-aws-cli)
- [Kiểm tra stack hiện có và GuardDuty](#kiểm-tra-stack-hiện-có-và-guardduty)
- [Kiểm tra quota Lambda](#kiểm-tra-quota-lambda)
- [Kiểm tra quyền truy cập Bedrock](#kiểm-tra-quyền-truy-cập-bedrock)
- [Tổng hợp kết quả](#tổng-hợp-kết-quả)

#### 5.2.1 Quyền IAM

Lần deploy đầu tiên (bootstrap CDK, tạo OIDC provider, deploy stack và kiểm thử) dùng một IAM user hoặc role có các quyền dưới đây. Sau đó GitHub Actions deploy qua OIDC, không lưu access key AWS nào trên GitHub.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "RoomLedgerWorkshop",
      "Effect": "Allow",
      "Action": [
        "apigateway:*", "bedrock:Get*", "bedrock:List*", "bedrock:InvokeModel",
        "budgets:ViewBudget", "ce:Get*", "cloudformation:*", "cloudfront:*", "cloudtrail:Describe*",
        "cloudtrail:Get*", "cloudwatch:*", "cognito-idp:*",
        "ec2:*", "ecr:*", "events:*", "guardduty:Get*", "guardduty:List*", "iam:*", "kms:*",
        "lambda:*", "logs:*", "rds:*", "s3:*", "secretsmanager:*",
        "servicequotas:Get*", "servicequotas:List*", "ses:*", "sns:*", "sqs:*",
        "ssm:*", "states:*", "sts:*", "tag:GetResources", "wafv2:*"
      ],
      "Resource": "*"
    }
  ]
}
```

Ngoài ra cần:

- Tài khoản AWS của nhóm ở region **ap-southeast-2 (Sydney)**. SCP của AWS Organization chặn các region khác.
- Một địa chỉ email để nhận cảnh báo CloudWatch và thử đăng ký Cognito.
- Origin của website production (ví dụ **https://app.example.com**), dùng cho CORS của bucket incoming. Stage **prod** bắt buộc có giá trị này; để trống hoặc **\*** thì **cdk synth** báo lỗi.

#### 5.2.2 Cài công cụ

Cài các công cụ sau và kiểm tra phiên bản:

```powershell
dotnet --version
node --version
cdk --version
git --version
aws --version
```

| Công cụ | Yêu cầu | Kết quả trên máy nhóm |
|---|---|---|
| .NET SDK | 8.0.x (cố định bởi **global.json**) | 8.0.428 |
| Node.js | 22 hoặc 24 (bản CDK hỗ trợ) | v26.13.1 (chạy được, nhưng CDK in cảnh báo "chưa kiểm thử") |
| AWS CDK CLI | v2 | 2.1149.0 |
| Git | bản mới | 2.56.1 |
| AWS CLI | v2 | v2 |

Nếu chưa có CDK CLI thì cài bằng:

```powershell
npm install -g aws-cdk
```

**Lưu ý:** Các script đóng gói trong **scripts/** cần **bash**. Trên Windows, lệnh **bash** trong **PATH** thường trỏ tới **WSL**, và sẽ lỗi nếu chưa cài bản Linux nào (**execvpe(/bin/bash) failed**). Hãy dùng **Git Bash**, có sẵn khi cài Git for Windows.

```powershell
& "C:\Program Files\Git\bin\bash.exe" --version
```

Sửa đường dẫn nếu Git cài ở ổ khác (trên máy nhóm là **D:\Program Files\Git\bin\bash.exe**). Dòng đầu phải là **GNU bash, version 5.x**.

#### 5.2.3 Cấu hình AWS CLI

1. Liệt kê các profile và chọn profile của tài khoản nhóm:

```powershell
aws configure list-profiles
```

Nếu chưa có profile nào, tạo bằng **aws configure** và chọn region mặc định **ap-southeast-2**.

2. Đặt region cho cửa sổ PowerShell hiện tại và kiểm tra danh tính đang đăng nhập:

```powershell
$env:AWS_REGION = "ap-southeast-2"
aws sts get-caller-identity --query Arn --output text
```

Kết quả là ARN của IAM user hoặc role. **Không** ghi số tài khoản vào tài liệu, ảnh chụp hay repository. Hãy làm mờ số tài khoản trong ảnh chụp.

#### 5.2.4 Kiểm tra stack hiện có và GuardDuty

1. Kiểm tra trong region chưa có stack RoomLedger nào:

```powershell
aws cloudformation list-stacks --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE UPDATE_ROLLBACK_COMPLETE --query "StackSummaries[?starts_with(StackName,'roomledger')].StackName" --output table
```

Kết quả phải rỗng. Nếu còn stack **roomledger-prod-\*** từ lần làm trước thì dọn trước (5.6).

2. Kiểm tra GuardDuty đã bật chưa:

```powershell
aws guardduty list-detectors
```

Mỗi region chỉ có **một** detector GuardDuty. Stack **roomledger-prod-security** sẽ tạo detector có bật S3 Protection.

- Nếu **DetectorIds** rỗng (**[]**, như tài khoản nhóm), deploy bình thường.
- Nếu đã có detector, thêm **-c createGuardDutyDetector=false** vào mọi lệnh **cdk** ở 5.3 và 5.4, nếu không stack security sẽ lỗi. Sau đó bật S3 Protection cho detector sẵn có trong GuardDuty console.

#### 5.2.5 Kiểm tra quota Lambda

```powershell
aws lambda get-account-settings --query "AccountLimit.ConcurrentExecutions"
```

Tài khoản mới thường có giới hạn **10**, tài khoản nhóm cũng vậy. AWS luôn giữ tối thiểu 10 lượt chạy không đặt trước, nên với giới hạn 10 thì **không** hàm nào đặt được reserved concurrency. Vì vậy code RoomLedger không đặt reserved concurrency. Vẫn deploy được, nhưng nên xin tăng ở **Service Quotas → AWS Lambda → Concurrent executions** trước buổi demo. Alarm **roomledger-prod-lambda-throttles** sẽ báo khi có Lambda bị throttle.

#### 5.2.6 Kiểm tra quyền truy cập Bedrock

Tính năng AI đọc đồng hồ dùng **Claude Haiku 4.5** qua inference profile liên vùng **au.anthropic.claude-haiku-4-5-20251001-v1:0** ở Sydney. Với mô hình Anthropic, tài khoản phải gửi form use case một lần trong **Amazon Bedrock console → Model access**. Hãy chắc chắn bạn đã mở case AWS Support xin thêm token Bedrock như hướng dẫn ở [5.1](../5.1-workshop-overview/).

Kiểm tra inference profile có sẵn:

```powershell
aws bedrock list-inference-profiles --region ap-southeast-2 --query "inferenceProfileSummaries[?inferenceProfileId=='au.anthropic.claude-haiku-4-5-20251001-v1:0'].[inferenceProfileId,status]" --output text
```

Kết quả mong đợi là **ACTIVE**.

![Kết quả kiểm tra chuẩn bị](/images/5-Workshop/5.2.png)

<div align="center"><i>Hình 5.2.1: Kết quả kiểm tra chuẩn bị</i></div>

#### 5.2.7 Xác minh địa chỉ email SES

RoomLedger gửi email thông báo qua Amazon SES. Khi tài khoản còn trong SES sandbox (xem [5.1](../5.1-workshop-overview/)), cả địa chỉ gửi lẫn mọi địa chỉ nhận đều phải được xác minh. Tạo identity cho địa chỉ gửi và địa chỉ dùng để thử:

```powershell
aws sesv2 create-email-identity --email-identity sender@example.com
aws sesv2 create-email-identity --email-identity tester@example.com
```

AWS gửi thư xác minh tới từng địa chỉ; mở thư và bấm link. Sau đó kiểm tra **VerifiedForSendingStatus** là **true**:

```powershell
aws sesv2 get-email-identity --email-identity sender@example.com --query VerifiedForSendingStatus
```

Địa chỉ gửi sẽ được truyền cho CDK ở bước sau bằng **-c sesSender=...**.

#### 5.2.8 Tổng hợp kết quả

| Kiểm tra | Kết quả trong tài khoản nhóm | Việc cần làm |
|---|---|---|
| Danh tính AWS CLI | IAM user, region ap-southeast-2 | OK |
| Stack RoomLedger | Chưa có | Bootstrap ở 5.3.2, deploy ở 5.4 |
| GuardDuty | Chưa có detector | Stack security sẽ tạo |
| Lambda concurrency | 10 | Xin tăng trước buổi demo |
| Bedrock inference profile | **ACTIVE** | OK |
| Công cụ | .NET 8, Node 26, CDK 2, Git, Git Bash | Dùng Node 22 hoặc 24; dùng Git Bash cho **scripts/** |
