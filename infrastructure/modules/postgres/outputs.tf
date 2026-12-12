output "address" {
  value = aws_db_instance.this.address
}

output "secret_arn" {
  description = "Secrets Manager secret with the user name and password."
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}

# Access to a database means access to the secret with its password.
output "access" {
  value = { type = "secret", arn = aws_db_instance.this.master_user_secret[0].secret_arn }
}
