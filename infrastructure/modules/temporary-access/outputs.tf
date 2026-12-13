output "info" {
  value = {
    role    = aws_iam_role.this.arn
    console = "https://signin.aws.amazon.com/switchrole?roleName=${aws_iam_role.this.name}&account=${data.aws_caller_identity.this.account_id}"
    until   = local.until
  }
}
