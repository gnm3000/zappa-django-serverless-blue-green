#!/usr/bin/env bash
set -euo pipefail

APP_NAME="my-zappa-django"
DEPLOYMENT_GROUP="my-zappa-django-dg"
SERVICE_ROLE_ARN="arn:aws:iam::<ACCOUNT_ID>:role/CodeDeployRole"
FUNCTION_NAME="zappa-myproj-dev"
ALIAS_NAME="prod"

echo "Creating CodeDeploy application (${APP_NAME})..."
aws deploy create-application \
  --application-name "${APP_NAME}" \
  --compute-platform Lambda >/dev/null 2>&1 || true

cat > bluegreen.json <<EOF
{
  "blueGreenUpdatePolicy": {
    "trafficRoutingConfiguration": {
      "timeBasedLinear": {
        "linearPercentage": 10,
        "linearInterval": 10
      },
      "type": "TimeBasedLinear"
    },
    "terminateBlueInstancesOnDeploymentSuccess": {
      "action": "TERMINATE",
      "terminationWaitTimeInMinutes": 0
    },
    "deploymentReadyOption": {
      "actionOnTimeout": "CONTINUE_DEPLOYMENT",
      "waitTimeInMinutes": 0
    }
  },
  "trafficRoutingConfig": {
    "type": "TimeBasedLinear",
    "timeBasedLinear": {
      "linearPercentage": 10,
      "linearInterval": 10
    }
  },
  "prodTrafficRoute": {
    "type": "LambdaFunction",
    "lambdaFunctionInfo": {
      "functionName": "${FUNCTION_NAME}",
      "aliasName": "${ALIAS_NAME}"
    }
  },
  "testTrafficRoute": {
    "type": "LambdaFunction",
    "lambdaFunctionInfo": {
      "functionName": "${FUNCTION_NAME}",
      "aliasName": "${ALIAS_NAME}"
    }
  }
}
EOF

echo "Creating deployment group (${DEPLOYMENT_GROUP})..."
aws deploy create-deployment-group \
  --application-name "${APP_NAME}" \
  --deployment-group-name "${DEPLOYMENT_GROUP}" \
  --service-role-arn "${SERVICE_ROLE_ARN}" \
  --blue-green-deployment-configuration file://bluegreen.json \
  --deployment-style deploymentType=BLUE_GREEN,deploymentOption=WITH_TRAFFIC_CONTROL \
  --auto-rollback-configuration enabled=true,events=DEPLOYMENT_FAILURE >/dev/null 2>&1 || true

cat <<EOF

Next steps:
1. Asegurate de crear el alias "${ALIAS_NAME}" en la Lambda:
   aws lambda create-alias --function-name ${FUNCTION_NAME} --name ${ALIAS_NAME} --function-version <INITIAL_VERSION>

2. Configurá API Gateway para apuntar al alias "prod":
   arn:aws:lambda:<REGION>:<ACCOUNT_ID>:function:${FUNCTION_NAME}:${ALIAS_NAME}

3. Creá los hook Lambdas:
   zip lambda_pre_traffic.zip lambda_pre_traffic.py
   zip lambda_post_traffic.zip lambda_post_traffic.py

   aws lambda create-function \
     --function-name ${FUNCTION_NAME}-pre-traffic \
     --runtime python3.10 \
     --role arn:aws:iam::<ACCOUNT_ID>:role/CodeDeployHookRole \
     --handler lambda_pre_traffic.lambda_handler \
     --zip-file fileb://lambda_pre_traffic.zip

   aws lambda create-function \
     --function-name ${FUNCTION_NAME}-post-traffic \
     --runtime python3.10 \
     --role arn:aws:iam::<ACCOUNT_ID>:role/CodeDeployHookRole \
     --handler lambda_post_traffic.lambda_handler \
     --zip-file fileb://lambda_post_traffic.zip

4. Setear API_GATEWAY_BASE_URL en ambos hooks.

EOF
