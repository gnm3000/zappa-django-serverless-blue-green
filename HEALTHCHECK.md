# Health Checks & Rollbacks

## Local `/health` smoke test
1. Run the Django server locally from the repo root:
   ```bash
   python manage.py runserver
   ```
2. Hit `http://127.0.0.1:8000/health/`. A plain `OK` response confirms that the view is wired correctly and returns HTTP 200.

## Invoke Lambda alias `prod`
Use the Lambda invoke API to hit the `prod` alias without going through API Gateway:
```bash
aws lambda invoke \
  --function-name zappa-myproj-dev \
  --qualifier prod \
  response.json
cat response.json
```
The response payload contains the HTML for the `/hello` endpoint. Use the CodeDeploy hook Lambdas to exercise `/health` through API Gateway end-to-end.

## Invoke a specific published version
```bash
aws lambda invoke \
  --function-name zappa-myproj-dev \
  --qualifier <VERSION_NUMBER> \
  response.json
```
Replace `<VERSION_NUMBER>` with the numeric version that you want to evaluate before shifting the alias.

## Manual rollback
If you need to force the alias back to a known good blue version:
```bash
aws lambda update-alias \
  --function-name zappa-myproj-dev \
  --name prod \
  --function-version <BLUE_VERSION>
```
`<BLUE_VERSION>` should be the previous, stable Lambda version captured from `aws lambda get-alias`.
