---
title: "4.5.6 Test and Monitor"
weight: 5
---

This section tests the deployed infrastructure using cURL and the AWS Console, ensuring everything is working as designed.

Test the API
The health endpoint requires no token. Open a terminal and run:

bash
curl -s ${API_URL}api/v1/health
(Expected: {"success":true,"message":"ok"})

Test Cognito Sign-up (Console)
Go to Cognito in the console.

Select the roomledger-prod-users pool.

Go to the Users tab and click Create user.

Enter an email address (e.g., test@example.com) and a password (e.g., Roomledger#2026).

Uncheck Mark phone number as verified (if required by your pool settings). Click Create user.

Click on the newly created user. Verify they are automatically added to the landlord group (under the Group memberships tab).

[!NOTE]
Because the post-confirmation Lambda runs in a private VPC subnet, it will attempt to write to RDS and add the user to the group behind the scenes. If the group membership doesn't appear immediately, wait a few seconds and refresh.

Test Photo Flow and Object Lock
S3 Upload (Console):

Go to S3 and open the roomledger-prod-incoming bucket.

Click Upload, add a small test.txt file, and click Upload.

Wait 30 seconds.

Go to CloudWatch > Log groups > /aws/lambda/roomledger-prod-photo-ingest. Open the latest log stream to verify the "Object Created" event was received (it will log "Bỏ qua object không có bản ghi photo").

Object Lock Verification (Console):

Go to S3 and open the roomledger-prod-evidence bucket.

Click Upload, add a file named k3.txt, and click Upload.

Click the Show versions toggle in the S3 object viewer.

Click the three dots (...) next to k3.txt and select Delete.

The console should return an AccessDenied error, proving Object Lock is protecting the file.

Monitor via Dashboard
Go to CloudWatch in the console.

In the left navigation pane, choose Dashboards.

Click on roomledger-prod. Verify that API metrics, Lambda invocations, and RDS metrics are populating.

[!NOTE]
Testing an Alarm: To force an alarm without writing a script, you can go to CloudWatch > All alarms, select the roomledger-prod-api-5xx alarm, click Actions, and choose Set state. Manually set it to ALARM to verify the SNS email triggers. Wait 5 minutes, and CloudWatch will naturally revert it to OK. (Note: AWS may have deprecated the "Set state" console button in favor of metric injection. If you don't see it, you can skip this check).
