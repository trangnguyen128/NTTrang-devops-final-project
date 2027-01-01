
# Reuse existing GitHub OIDC provider
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

data "aws_caller_identity" "current" {}

# GitHub Actions IAM Role
resource "aws_iam_role" "github_actions" {
  name = "capstone-github-actions-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = data.aws_iam_openid_connect_provider.github.arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:trangnguyen128@190387500/NTTrang-devops-final-project@1512199689:ref:refs/heads/infrastructure"
        }
      }
    }]
  })
}

# SSM deployment document
resource "aws_ssm_document" "github_actions_deploy" {
  name            = "capstone-deploy-github-actions"
  document_type   = "Command"
  document_format = "YAML"
  target_type     = "/AWS::EC2::Instance"

  content = file("${path.module}/capstone-deploy-github-actions.yaml")

  lifecycle {
    prevent_destroy = true
  }
}

# Permissions to deploy only to the Terraform-managed EC2
resource "aws_iam_policy" "github_actions_deploy" {
  name = "capstone-github-actions-deploy-policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "ssm:SendCommand"
        Resource = [
          "arn:aws:ssm:ap-southeast-1:${data.aws_caller_identity.current.account_id}:document/${aws_ssm_document.github_actions_deploy.name}",
          aws_instance.app_server[0].arn
        ]
      },
      {
        Effect   = "Allow"
        Action   = "ssm:GetCommandInvocation"
        Resource = "*"
      }
    ]
  })
}

# Attach policy to GitHub Actions role
resource "aws_iam_role_policy_attachment" "github_actions" {
  role       = aws_iam_role.github_actions.name
  policy_arn = aws_iam_policy.github_actions_deploy.arn
}

