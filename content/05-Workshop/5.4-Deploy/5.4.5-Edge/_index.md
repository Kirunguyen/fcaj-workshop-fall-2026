---
title : "Edge (CloudFront)"
date : 2026-11-29
weight : 5
chapter : false
pre : " <b> 5.4.5 </b> "
---

#### 5.4.5.1 Deploy the stack

```powershell
cdk deploy roomledger-$STAGE-edge @CTX --require-approval never
```

- A private S3 bucket **roomledger-&lt;stage&gt;-web** for the Angular web app, readable only by CloudFront through **Origin Access Control**.
- An **Amazon CloudFront** distribution (**PriceClass_100**): **/api/\*** goes to API Gateway without caching (the **Authorization** header and query string are passed through), everything else is served from the web bucket with **index.html** as the default page.
- No AWS WAF on CloudFront: a CloudFront-scoped WAF must live in **us-east-1**, which the organization's SCP blocks, so this stack runs in the same region as the API.

CDK also checks the stacks this one depends on; they report **(no changes)**. Result in our account (**dev**): edge 215 s, exit code 0, 4.2 minutes in total. Note the **WebUrl** output.

![Deploy edge (1/2)](/images/5-Workshop/5.4.5-edge-1.png)

<div align="center"><i>Figure 5.4.5.1: Deploy edge (1/2)</i></div>

![Deploy edge (2/2)](/images/5-Workshop/5.4.5-edge-2.png)

<div align="center"><i>Figure 5.4.5.2: Deploy edge (2/2)</i></div>

#### 5.4.5.2 Check the result

```powershell
$WEB_URL = aws cloudformation describe-stacks --stack-name roomledger-$STAGE-edge --query "Stacks[0].Outputs[?OutputKey=='WebUrl'].OutputValue" --output text
curl.exe -s -w "  HTTP %{http_code}`n" "$WEB_URL/api/v1/health"
curl.exe -s -o NUL -w "HTTP %{http_code}`n" "$WEB_URL/"
```

| Check | Expected (our result, **dev**) |
|---|---|
| **GET &lt;WebUrl&gt;/api/v1/health** | **{"success":true,"message":"ok"}**, HTTP 200: CloudFront forwards **/api/\*** to API Gateway |
| **GET &lt;WebUrl&gt;/** | HTTP 403 until the web app is uploaded, because the web bucket is still empty |

#### 5.4.5.3 Build and upload the web app

The Angular app calls the API through the same CloudFront domain (**/api/v1**), so it only needs the Cognito **users** pool and its app client. Run from the repository root:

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

git checkout -- src\environments\environment.production.ts   # put the placeholders back
```

- **build:prod** first runs **scripts/check-env.mjs**, which stops the build if the Cognito values are still **YOUR_\***.
- The pool ID and client ID are not secrets (they end up in the browser JavaScript), but keep the placeholders in the repository so every stage fills in its own values.

Result in our account (**dev**): build 6 s (initial bundle 482 kB, about 124 kB compressed), 90 files (1.78 MB) uploaded, and **GET &lt;WebUrl&gt;/** and **GET &lt;WebUrl&gt;/login** both return HTTP 200 **text/html**.

![Build and upload the web app](/images/5-Workshop/5.4.5-frontend.png)

<div align="center"><i>Figure 5.4.5.3: Build and upload the web app</i></div>

#### 5.4.5.4 Set the real web origin

Until now **webOrigin** was the placeholder **https://example.com**. Two stacks use it: **storage** (CORS rule of the **incoming** bucket, so the browser can upload photos with presigned URLs) and **ai** (links to the web app in notification emails). Set it to the CloudFront URL and deploy those two stacks again:

```powershell
cd ..\..\infra\RoomLedger.Cdk
$CTX[3] = "webOrigin=$WEB_URL"
cdk deploy roomledger-$STAGE-storage roomledger-$STAGE-ai @CTX --require-approval never

$ACCOUNT_ID = aws sts get-caller-identity --query Account --output text
aws s3api get-bucket-cors --bucket roomledger-$STAGE-incoming-$ACCOUNT_ID --query "CORSRules[].AllowedOrigins" --output text
```

Result in our account (**dev**): storage 39 s, ai 21 s, exit code 0, 2.1 minutes in total. The CORS rule of the incoming bucket and the **WEB_ORIGIN** variable of the **notify** Lambda now hold the CloudFront URL. From now on, keep this **webOrigin** in **$CTX** for every **cdk** command; otherwise CDK puts **https://example.com** back.

![Redeploy with the real web origin (1/2)](/images/5-Workshop/5.4.5-weborigin-1.png)

<div align="center"><i>Figure 5.4.5.4: Redeploy with the real web origin (1/2)</i></div>

![Redeploy with the real web origin (2/2)](/images/5-Workshop/5.4.5-weborigin-2.png)

<div align="center"><i>Figure 5.4.5.5: Redeploy with the real web origin (2/2)</i></div>

All 10 stacks of the stage are deployed and the web app is online at **&lt;WebUrl&gt;**.
