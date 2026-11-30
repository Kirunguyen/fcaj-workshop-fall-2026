---
title : "Bootstrap CDK và tạo OIDC provider"
date : 2026-11-29
weight : 2
chapter : false
pre : " <b> 5.3.2 </b> "
---

#### 5.3.2.1 Bootstrap CDK

Bootstrap tạo stack **CDKToolkit**: một bucket S3 chứa asset (gói Lambda, template) và các IAM role mà CDK dùng để deploy. Mỗi tài khoản và region chỉ làm một lần.

1. Lưu số tài khoản vào biến. Không in ra hay ghi số này vào tài liệu nào:

```powershell
$env:AWS_REGION = "ap-southeast-2"
$ACCOUNT_ID = aws sts get-caller-identity --query Account --output text
```

2. Bootstrap region Sydney:

```powershell
cdk bootstrap "aws://$ACCOUNT_ID/ap-southeast-2"
```

Dòng cuối phải là **Environment aws://&lt;account&gt;/ap-southeast-2 bootstrapped**. Nếu region đã được bootstrap từ trước thì dòng này kết thúc bằng **(no changes)**.

3. Kiểm tra stack **CDKToolkit** ở trạng thái **CREATE_COMPLETE**:

```powershell
aws cloudformation describe-stacks --stack-name CDKToolkit --query "Stacks[0].StackStatus"
```

#### 5.3.2.2 Tạo GitHub OIDC provider

Stack **roomledger-prod-security** tạo role **roomledger-prod-github-deploy** để GitHub Actions assume qua OIDC, và chỉ chấp nhận token từ nhánh **main** của repository. Nhờ vậy không có access key AWS nào lưu trên GitHub. Mỗi tài khoản chỉ có **một** provider cho **token.actions.githubusercontent.com**.

1. Kiểm tra tài khoản đã có provider chưa:

```powershell
aws iam list-open-id-connect-providers
```

2. Nếu danh sách rỗng, hoặc không có ARN nào kết thúc bằng **oidc-provider/token.actions.githubusercontent.com**, thì tạo:

```powershell
aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com --client-id-list sts.amazonaws.com --query OpenIDConnectProviderArn
```

Nếu provider đã có thì bỏ qua bước này: tạo lần hai sẽ lỗi **EntityAlreadyExists**.

#### 5.3.2.3 Liệt kê các stack của stage prod

```powershell
cd src\infra\RoomLedger.Cdk
cdk list -c stage=prod -c webOrigin=https://example.com
```

Kết quả phải có 10 stack: **roomledger-prod-network**, **-security**, **-data**, **-storage**, **-auth**, **-api**, **-observability**, **-workflow**, **-ai** và **-edge**. Thay **https://example.com** bằng origin thật của website production khi đã có.

![Bootstrap, OIDC và cdk list](/images/5-Workshop/5.3.2-bootstrap-oidc.png)

<div align="center"><i>Hình 5.3.2.1: Bootstrap, OIDC và cdk list</i></div>

**Ghi chú:** Với các bản Node.js mà CDK chưa kiểm thử (ví dụ v26), mọi lệnh **cdk** đều in một khung cảnh báo lớn. Cảnh báo này không làm hỏng gì, nhưng nên dùng **Node.js 22 hoặc 24** như ghi ở 5.2. Muốn ẩn khung này thì chạy **$env:JSII_SILENCE_WARNING_UNTESTED_NODE_VERSION = "1"**.

Tài khoản đã sẵn sàng để deploy.
