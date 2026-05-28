The Private and Public have duplicate subnets. Updated the Private Subnet to 10.0.2.0/24

Added the aws_lambda_permission resource (before the API Gateway). This grants apigateway.amazonaws.com the lambda:InvokeFunction action, scoped to this API.

The integration_url for aws_apigatewayv2_integration requires the invoke_arn, not arn - you actually left a comment stating this in the original file.

Note: I also fixed the encoding