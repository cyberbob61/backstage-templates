output "address" {
  value = "https://${aws_cloudfront_distribution.this.domain_name}"
}

output "bucket" {
  value = aws_s3_bucket.this.bucket
}

output "distribution" {
  value = aws_cloudfront_distribution.this.id
}

output "upload_role" {
  value = aws_iam_role.upload.arn
}

output "access" {
  value = { type = "s3-bucket", arn = aws_s3_bucket.this.arn }
}
