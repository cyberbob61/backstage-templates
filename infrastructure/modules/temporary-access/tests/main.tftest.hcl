# Runs without AWS: terraform init -backend=false && terraform test
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{}" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
}

variables {
  name        = "fix-orders"
  prefix      = "acme"
  environment = "prod"
  owner       = "payments"
  person      = "ann@example.com"
  last_day    = "2030-01-31"
  grants      = [{ type = "s3-bucket", arn = "arn:aws:s3:::files" }]
}

run "one_person_until_the_last_day" {
  command = apply
  assert {
    condition = toset([for c in data.aws_iam_policy_document.trust.statement[0].condition : "${c.test} ${c.variable} ${join(",", c.values)}"]) == toset([
      "StringLike aws:userid *:ann@example.com",
      "ArnLike aws:PrincipalArn arn:aws:iam::123456789012:role/aws-reserved/sso.amazonaws.com/*",
      "DateLessThan aws:CurrentTime 2030-01-31T23:59:59Z",
    ])
    error_message = "Only this person, only through Identity Center, only until the last day"
  }
  assert {
    condition     = aws_iam_role.this.name == "acme-prod-temp-fix-orders"
    error_message = "Wrong name"
  }
}

run "no_wildcards" {
  command = plan
  variables {
    person = "*"
  }
  expect_failures = [var.person]
}

run "a_real_date" {
  command = plan
  variables {
    last_day = "2030-02-31"
  }
  expect_failures = [var.last_day]
}
