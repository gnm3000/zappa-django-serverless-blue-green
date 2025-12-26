# Blue/Green Canary Deployments for Django + Zappa

This repository is wired for automated 10% linear canary deployments every 10 minutes using:

- Django running on AWS Lambda via Zappa.
- GitHub Actions for CI/CD.
- AWS CodeDeploy to shift traffic between Lambda versions with the `prod` alias.
- PreTraffic and PostTraffic Lambda hooks that call `/health` to guard releases.

## Deployment flow
1. A developer pushes to `main`.
2. `.github/workflows/deploy.yml` runs:
   - `build` job installs dependencies and runs `python manage.py check`.
   - `package` job installs Zappa, runs `zappa update dev`, and publishes the latest code to Lambda.
   - `deploy` job triggers `aws deploy create-deployment` with an AppSpec built from `appspec.yml`.
3. CodeDeploy shifts the `prod` alias from the current version to `$LATEST` with the `CodeDeployDefault.LambdaLinear10PercentEvery10Minutes` config.
4. Hook Lambdas (`lambda_pre_traffic.py` and `lambda_post_traffic.py`) call `/health` on API Gateway before and after traffic shifting. If either fails, CodeDeploy stops and rolls back.

## Lambda versions & aliasing
- Zappa deploys to the function `zappa-myproj-dev`. `$LATEST` always reflects the most recent `zappa update dev`.
- The `prod` alias points to the stable production version. CodeDeploy updates the alias through deployment waves instead of swapping traffic instantly.
- `appspec.yml` describes the alias, current version (fetched at runtime in the workflow), target version (`latest`), and hook names.

## Hooks
- `lambda_pre_traffic.py` and `lambda_post_traffic.py` must be deployed as standalone Lambda functions (`zappa-myproj-dev-pre-traffic` and `zappa-myproj-dev-post-traffic`) and granted invoke permissions from CodeDeploy.
- Set the `API_GATEWAY_BASE_URL` environment variable on each hook so that they can reach `https://<restapi>.execute-api.<region>.amazonaws.com/<stage>/`.
- The hooks use Python’s built-in `urllib.request` to avoid extra dependencies and raise an exception if `/health` does not return HTTP 200. CodeDeploy treats any exception as a deployment failure.

### Deploying the hook Lambdas
1. Package the handlers:
   ```bash
   zip lambda_pre_traffic.zip lambda_pre_traffic.py
   zip lambda_post_traffic.zip lambda_post_traffic.py
   ```
2. Create the functions (replace `<ACCOUNT_ID>` with your account number):
   ```bash
   aws lambda create-function \
     --function-name zappa-myproj-dev-pre-traffic \
     --runtime python3.10 \
     --role arn:aws:iam::<ACCOUNT_ID>:role/CodeDeployHookRole \
     --handler lambda_pre_traffic.lambda_handler \
     --zip-file fileb://lambda_pre_traffic.zip

   aws lambda create-function \
     --function-name zappa-myproj-dev-post-traffic \
     --runtime python3.10 \
     --role arn:aws:iam::<ACCOUNT_ID>:role/CodeDeployHookRole \
     --handler lambda_post_traffic.lambda_handler \
     --zip-file fileb://lambda_post_traffic.zip
   ```
3. Configure the health-check base URL on each hook:
   ```bash
   aws lambda update-function-configuration \
     --function-name zappa-myproj-dev-pre-traffic \
     --environment "Variables={API_GATEWAY_BASE_URL=https://yourapiid.execute-api.us-east-1.amazonaws.com/prod/}"
   aws lambda update-function-configuration \
     --function-name zappa-myproj-dev-post-traffic \
     --environment "Variables={API_GATEWAY_BASE_URL=https://yourapiid.execute-api.us-east-1.amazonaws.com/prod/}"
   ```
4. Ensure the IAM role `arn:aws:iam::<ACCOUNT_ID>:role/CodeDeployHookRole` trusts CodeDeploy so it can invoke these functions.

## Django `/health` endpoint
1. `app/views.py`
   ```python
   from django.http import HttpResponse


   def health(request):
       return HttpResponse("OK")
   ```
2. `myproj/urls.py`
   ```python
   from django.urls import path
   from app.views import health

   urlpatterns = [
       path("health/", health),
   ]
   ```
   The GitHub hook Lambdas and manual health checks call this endpoint.

## Rollbacks
- Automatic: CodeDeploy auto-rollbacks on `DEPLOYMENT_FAILURE` because `codedeploy_create.sh` enables it for the deployment group.
- Manual: run `aws lambda update-alias --function-name zappa-myproj-dev --name prod --function-version <BLUE_VERSION>` to instantly promote the previous version. See `HEALTHCHECK.md` for more rollback/validation tips.

## Observability
- Tail Lambda logs locally with:
  ```bash
  zappa tail dev
  ```
- The hook Lambdas should log their HTTP status codes and failure reasons (extend the scripts if you need more verbosity).

## Requirements
- Secrets in the GitHub repository:
  - `AWS_ACCESS_KEY_ID`
  - `AWS_SECRET_ACCESS_KEY`
  - `AWS_REGION`
- An S3 bucket that Zappa can upload to (set in `zappa_settings.json`).
- A CodeDeploy application/deployment group created with `codedeploy_create.sh`.
- API Gateway (or Lambda URL) configured to invoke the `prod` alias ARN.
