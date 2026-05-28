# ---------------------------------------------------------------------------------
# Task 2: VPC module
# ---------------------------------------------------------------------------------
# TODO: Uncomment and complete this block once your module is implemented.
#
module "vpc" {
  source = "../../modules/vpc"

  name                 = "${var.environment}-vpc"
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.availability_zones
  public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnet_cidrs = ["10.0.11.0/24", "10.0.12.0/24"]
  enable_nat_gateway   = false

  tags = {
    Environment = var.environment
  }
}


# ---------------------------------------------------------------------------------
# Task 3: Lambda IAM execution role
# ---------------------------------------------------------------------------------
# TODO: Add an aws_iam_role for Lambda
#   - The trust policy must allow "lambda.amazonaws.com" to assume the role
#
# TODO: Attach the AWS-managed AWSLambdaBasicExecutionRole policy
#   policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
#
# TODO: Attach the AWS-managed AWSLambdaVPCAccessExecutionRole policy
#   (required for Lambda functions deployed inside a VPC)
#   policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"

resource "aws_iam_role" "lambda_execution" {
  name = "${var.environment}-lambda-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Environment = var.environment
  }
}

resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy_attachment" "lambda_vpc_execution" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}


# ---------------------------------------------------------------------------------
# Task 3: Lambda function
# ---------------------------------------------------------------------------------
# TODO: Add an aws_lambda_function resource
#   - function_name: choose a descriptive name
#   - role:          reference the IAM role ARN you created above
#   - handler:       "handler.handler"
#   - runtime:       "python3.12"
#   - filename:      "${path.module}/../../lambda/handler.zip"
#   - Deploy into a private subnet of your VPC (vpc_config block)

resource "aws_lambda_function" "api" {
  function_name = "${var.environment}-api"
  role           = aws_iam_role.lambda_execution.arn
  handler        = "handler.handler"
  runtime        = "python3.12"
  filename       = "${path.module}/../../lambda/handler.zip"

  vpc_config {
    subnet_ids         = [module.vpc.private_subnet_ids[0]]
    security_group_ids = [module.vpc.default_security_group_id]
  }

  environment {
    variables = {
      ENVIRONMENT = var.environment
    }
  }

  tags = {
    Environment = var.environment
  }
}

# ---------------------------------------------------------------------------------
# Task 4: API Gateway (REST API)
# ---------------------------------------------------------------------------------

# TODO: Add an aws_api_gateway_rest_api resource
#   - name = "${var.environment}-api"

resource "aws_api_gateway_rest_api" "api" {
  name = "${var.environment}-api"

  tags = {
    Environment = var.environment
  }
}

# TODO: Add an aws_api_gateway_resource for the catch-all proxy path
#   - rest_api_id = <rest api id>
#   - parent_id   = <root resource id>  # aws_api_gateway_rest_api.<name>.root_resource_id
#   - path_part   = "{proxy+}"

resource "aws_api_gateway_resource" "proxy" {
  rest_api_id = aws_api_gateway_rest_api.api.id
  parent_id   = aws_api_gateway_rest_api.api.root_resource_id
  path_part   = "{proxy+}"
}

# TODO: Add an aws_api_gateway_method on the proxy resource
#   - rest_api_id   = <rest api id>
#   - resource_id   = <proxy resource id>
#   - http_method   = "ANY"
#   - authorization = "NONE"

resource "aws_api_gateway_method" "proxy" {
  rest_api_id      = aws_api_gateway_rest_api.api.id
  resource_id      = aws_api_gateway_resource.proxy.id
  http_method      = "ANY"
  authorization    = "NONE"
}

# TODO: Add an aws_api_gateway_integration on the proxy resource
#   - rest_api_id             = <rest api id>
#   - resource_id             = <proxy resource id>
#   - http_method             = <method>.http_method
#   - type                    = "AWS_PROXY"
#   - integration_http_method = "POST"  # Lambda is always invoked via POST internally
#   - uri                     = aws_lambda_function.api.invoke_arn

resource "aws_api_gateway_integration" "proxy" {
  rest_api_id             = aws_api_gateway_rest_api.api.id
  resource_id             = aws_api_gateway_resource.proxy.id
  http_method             = aws_api_gateway_method.proxy.http_method
  type                    = "AWS_PROXY"
  integration_http_method = "POST"
  uri                     = aws_lambda_function.api.invoke_arn
}

# TODO: Add an aws_api_gateway_deployment
#   - rest_api_id = <rest api id>
#   - Add a depends_on referencing the method and integration
#     (deployment must happen after routes are configured)

resource "aws_api_gateway_deployment" "api" {
  rest_api_id = aws_api_gateway_rest_api.api.id

  depends_on = [
    aws_api_gateway_method.proxy,
    aws_api_gateway_integration.proxy
  ]
}

# TODO: Add an aws_api_gateway_stage
#   - rest_api_id   = <rest api id>
#   - deployment_id = <deployment id>
#   - stage_name    = var.environment

resource "aws_api_gateway_stage" "api" {
  rest_api_id   = aws_api_gateway_rest_api.api.id
  deployment_id = aws_api_gateway_deployment.api.id
  stage_name    = var.environment
}

# TODO: Add an aws_lambda_permission so API Gateway can invoke the function
#   - function_name = aws_lambda_function.api.function_name
#   - action        = "lambda:InvokeFunction"
#   - principal     = "apigateway.amazonaws.com"
#   - source_arn    = "${aws_api_gateway_rest_api.<name>.execution_arn}/*/*"

resource "aws_lambda_permission" "api_gateway" {
  function_name = aws_lambda_function.api.function_name
  action        = "lambda:InvokeFunction"
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.api.execution_arn}/*/*"
}
