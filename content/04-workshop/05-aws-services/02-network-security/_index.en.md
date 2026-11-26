---
title: "4.5.2 Deploy Network and Security"
weight: 5
---

This section deploys the VPC and the IAM roles required for CI/CD.

## Deploy the stacks

Run the following from your terminal in the **src/infra/RoomLedger.Cdk** directory. _(Type y when prompted to confirm IAM changes)_.

```bash
export AWS_REGION=ap-southeast-2
export WEB_ORIGIN=https://<prod web domain>
export CTX="-c stage=prod -c webOrigin=$WEB_ORIGIN"


cdk deploy roomledger-prod-network roomledger-prod-security $CTX
```

## Verify the VPC and Endpoints (Console)

1. In the AWS Console search bar, type `VPC` and select it.

2. In the left navigation pane, verify there are no NAT Gateways and no Internet Gateways attached to your `roomledger-prod` VPC.

3. In the left navigation pane, choose **Endpoints**.

4. Filter or look for the two endpoints created:

   - `com.amazonaws.ap-southeast-2.s3` (Type: Gateway)

   - `com.amazonaws.ap-southeast-2.cognito-idp` (Type: Interface)

   - Note: The Cognito endpoint should show 2 subnets and a security group `roomledger-prod-lambda-sg`.

![alt text](/assets/4.5.2-image1.png)
![alt text](/assets/4.5.2-image2.png)

## Verify the GitHub OIDC Role (Console)

1. In the AWS Console search bar, type `IAM` and select it.

2. In the IAM Console, choose **Roles** in the left navigation pane.

3. Search for and click on `roomledger-prod-github-deploy`.

4. On the **Trust relationships** tab, click **Edit trust policy**.

5. Verify that the Condition blocks the role from being assumed by anything other than the main branch of your repository **(repo:TuanRus/RoomLedger:ref:refs/heads/main)**.
