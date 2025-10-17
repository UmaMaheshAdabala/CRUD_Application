# DynamoDb Table

resource "aws_dynamodb_table" "my-db" {
  name         = "userDB"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"
  attribute {
    name = "id"
    type = "S"
  }

}


# IAM Role

resource "aws_iam_role" "lambda-role" {
  name = "lambda-execution-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      },
    ]
  })
}

# Policy to Attach DB Permissions

resource "aws_iam_policy" "lambda-dynamodb-role" {
  name = "lambda-dynamodb-policy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "dynamodb:PutItem",
          "dynamodb:GetItem",
          "dynamodb:UpdateItem",
          "dynamodb:DeleteItem",
          "dynamodb:Scan",
          "dynamodb:Query"
        ]
        Effect   = "Allow"
        Resource = aws_dynamodb_table.my-db.arn
      },
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Effect   = "Allow"
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })

}

# Attach Policy to Role

resource "aws_iam_policy_attachment" "name" {
  name       = "lambda-dynamodb-attachment"
  roles      = [aws_iam_role.lambda-role.name]
  policy_arn = aws_iam_policy.lambda-dynamodb-role.arn
}

#  Lambda Function code block
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/../lambdaFn"
  output_path = "${path.module}/lambda.zip"
}


# Lambda Function
resource "aws_lambda_function" "my_lambda" {
  function_name = "my-lambda"
  role          = aws_iam_role.lambda-role.arn
  handler       = "user.handler"
  runtime       = "nodejs18.x"
  filename      = data.archive_file.lambda_zip.output_path


}

# API Gateway

resource "aws_apigatewayv2_api" "crud_api" {
  name          = "my-api"
  protocol_type = "HTTP"
}

# API Gateway Integration
resource "aws_apigatewayv2_integration" "lambda_integration" {
  api_id                 = aws_apigatewayv2_api.crud_api.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.my_lambda.arn
  integration_method     = "POST"
  payload_format_version = "2.0"
}

# API Gateway Route

# POST call
resource "aws_apigatewayv2_route" "post_route" {
  api_id    = aws_apigatewayv2_api.crud_api.id
  route_key = "POST /users"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

# Get call
resource "aws_apigatewayv2_route" "get_route" {
  api_id    = aws_apigatewayv2_api.crud_api.id
  route_key = "GET /users/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

# Get All

resource "aws_apigatewayv2_route" "get_all_route" {
  api_id    = aws_apigatewayv2_api.crud_api.id
  route_key = "GET /users"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

# Put call
resource "aws_apigatewayv2_route" "put_route" {
  api_id    = aws_apigatewayv2_api.crud_api.id
  route_key = "PUT /users/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}
# Delete call
resource "aws_apigatewayv2_route" "delete_route" {
  api_id    = aws_apigatewayv2_api.crud_api.id
  route_key = "DELETE /users/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

#Stage
resource "aws_apigatewayv2_stage" "name" {
  api_id      = aws_apigatewayv2_api.crud_api.id
  name        = "dev"
  auto_deploy = true
}

# Permission for API Gateway to invoke Lambda
resource "aws_lambda_permission" "api_gateway_permission" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.my_lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.crud_api.execution_arn}/*/*"
}

output "api_endpoint" {
  value = aws_apigatewayv2_stage.name.invoke_url
}
