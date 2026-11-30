---
title : "Edge (CloudFront)"
date : 2026-11-29
weight : 5
chapter : false
pre : " <b> 5.4.5 </b> "
---

#### 5.4.5.1 Deploy stack

```powershell
cdk deploy roomledger-$STAGE-edge @CTX --require-approval never
```

- Một bucket S3 riêng tư **roomledger-&lt;stage&gt;-web** chứa web app Angular, chỉ CloudFront đọc được qua **Origin Access Control**.
- Một distribution **Amazon CloudFront** (**PriceClass_100**): đường dẫn **/api/\*** chuyển tới API Gateway, không cache (giữ nguyên header **Authorization** và query string); các đường dẫn còn lại lấy từ bucket web, trang mặc định là **index.html**.
- Không gắn AWS WAF cho CloudFront: WAF phạm vi CloudFront bắt buộc nằm ở **us-east-1**, mà SCP của tổ chức chặn region này, nên stack chạy cùng region với API.

CDK cũng kiểm tra các stack mà stack này phụ thuộc; chúng báo **(no changes)**. Kết quả trên tài khoản nhóm (**dev**): edge 215 giây, mã thoát 0, tổng 4,2 phút. Ghi lại output **WebUrl**.

![Deploy edge (1/2)](/images/5-Workshop/5.4.5-edge-1.png)

<div align="center"><i>Hình 5.4.5.1: Deploy edge (1/2)</i></div>

![Deploy edge (2/2)](/images/5-Workshop/5.4.5-edge-2.png)

<div align="center"><i>Hình 5.4.5.2: Deploy edge (2/2)</i></div>

#### 5.4.5.2 Kiểm tra kết quả

```powershell
$WEB_URL = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-edge --query "Stacks[0].Outputs[?OutputKey=='WebUrl'].OutputValue" --output text
curl.exe -s -w "  HTTP %{http_code}`n" "$WEB_URL/api/v1/health"
curl.exe -s -o NUL -w "HTTP %{http_code}`n" "$WEB_URL/"
```

| Kiểm tra | Mong đợi (kết quả nhóm, **dev**) |
|---|---|
| **GET &lt;WebUrl&gt;/api/v1/health** | **{"success":true,"message":"ok"}**, HTTP 200: CloudFront chuyển **/api/\*** sang API Gateway |
| **GET &lt;WebUrl&gt;/** | HTTP 403 cho tới khi upload web app, vì bucket web còn trống |

#### 5.4.5.3 Build và upload web app

Web app Angular gọi API qua chính domain CloudFront (**/api/v1**), nên chỉ cần thông tin Cognito **users** pool và app client của nó. Chạy ở thư mục gốc repository:

```powershell
cd src\frontend\roomledger-web
$POOL = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-auth --query "Stacks[0].Outputs[?OutputKey=='UsersPoolId'].OutputValue" --output text
$CLIENT = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-auth --query "Stacks[0].Outputs[?OutputKey=='UsersClientId'].OutputValue" --output text
(Get-Content src\environments\environment.production.ts -Raw).Replace("YOUR_USERS_POOL_ID",$POOL).Replace("YOUR_USERS_CLIENT_ID",$CLIENT) | Set-Content src\environments\environment.production.ts -NoNewline

npm run build:prod

$BUCKET = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-edge --query "Stacks[0].Outputs[?OutputKey=='WebBucketName'].OutputValue" --output text
aws s3 sync dist\roomledger-web\browser "s3://$BUCKET" --delete --only-show-errors

$WEB_URL = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-edge --query "Stacks[0].Outputs[?OutputKey=='WebUrl'].OutputValue" --output text
$DIST = aws cloudfront list-distributions --query "DistributionList.Items[?DomainName=='$(([uri]$WEB_URL).Host)'].Id" --output text
aws cloudfront create-invalidation --distribution-id $DIST --paths "/*" --query "Invalidation.Status" --output text
curl.exe -s -o NUL -w "HTTP %{http_code}  %{content_type}`n" "$WEB_URL/"

git checkout -- src\environments\environment.production.ts   # trả lại giá trị mẫu
```

- **build:prod** chạy **scripts/check-env.mjs** trước, script này dừng build nếu giá trị Cognito vẫn còn **YOUR_\***.
- Pool ID và client ID không phải bí mật (chúng nằm trong JavaScript của trình duyệt), nhưng repository vẫn giữ giá trị mẫu để mỗi stage tự điền giá trị của mình.

Kết quả trên tài khoản nhóm (**dev**): build 6 giây (gói ban đầu 482 kB, khoảng 124 kB khi nén), upload 90 file (1,78 MB), **GET &lt;WebUrl&gt;/** và **GET &lt;WebUrl&gt;/login** đều trả HTTP 200 **text/html**.

![Build và upload web app](/images/5-Workshop/5.4.5-frontend.png)

<div align="center"><i>Hình 5.4.5.3: Build và upload web app</i></div>

#### 5.4.5.4 Đặt web origin thật

Từ đầu tới giờ **webOrigin** vẫn là giá trị tạm **https://example.com**. Hai stack dùng giá trị này: **storage** (quy tắc CORS của bucket **incoming**, để trình duyệt upload ảnh bằng presigned URL) và **ai** (đường dẫn về web app trong email thông báo). Đổi sang URL CloudFront rồi deploy lại hai stack đó:

```powershell
cd ..\..\infra\RoomLedger.Cdk
$CTX[3] = "webOrigin=$WEB_URL"
cdk deploy roomledger-$STAGE-storage roomledger-$STAGE-ai @CTX --require-approval never

$ACCOUNT_ID = aws sts get-caller-identity --query Account --output text
aws s3api get-bucket-cors --bucket roomledger-$STAGE-incoming-$ACCOUNT_ID --query "CORSRules[].AllowedOrigins" --output text
```

Kết quả trên tài khoản nhóm (**dev**): storage 39 giây, ai 21 giây, mã thoát 0, tổng 2,1 phút. Quy tắc CORS của bucket incoming và biến **WEB_ORIGIN** của Lambda **notify** giờ đã là URL CloudFront. Từ đây luôn giữ **webOrigin** này trong **$CTX** cho mọi lệnh **cdk**, nếu không CDK sẽ đặt lại **https://example.com**.

![Deploy lại với web origin thật (1/2)](/images/5-Workshop/5.4.5-weborigin-1.png)

<div align="center"><i>Hình 5.4.5.4: Deploy lại với web origin thật (1/2)</i></div>

![Deploy lại với web origin thật (2/2)](/images/5-Workshop/5.4.5-weborigin-2.png)

<div align="center"><i>Hình 5.4.5.5: Deploy lại với web origin thật (2/2)</i></div>

Đủ 10 stack của stage đã được deploy và web app đã chạy tại **&lt;WebUrl&gt;**.
