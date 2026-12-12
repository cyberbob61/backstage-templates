output "name" {
  value = aws_s3_bucket.this.bucket
}

output "arn" {
  value = aws_s3_bucket.this.arn
}

output "access" {
  value = { type = "s3-bucket", arn = aws_s3_bucket.this.arn }
}
