output "name" {
  value = aws_dynamodb_table.this.name
}

output "access" {
  value = { type = "dynamodb-table", arn = aws_dynamodb_table.this.arn }
}
