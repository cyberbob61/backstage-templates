variable "name" {
  type        = string
  description = "Short name, without the environment."
}

variable "prefix" {
  type        = string
  description = "Company prefix, the first part of the full name."
}

variable "environment" {
  type = string
}

variable "owner" {
  type        = string
  description = "Team that answers for the access."
}

variable "person" {
  type        = string
  description = "User name in IAM Identity Center, usually an email address."
  validation {
    condition     = can(regex("^[A-Za-z0-9._+=@-]+$", var.person))
    error_message = "Use letters, digits and . _ + = @ - only."
  }
}

variable "last_day" {
  type        = string
  description = "The access ends after this day (UTC), for example 2030-01-31."
  validation {
    condition     = can(formatdate("YYYY", "${var.last_day}T23:59:59Z"))
    error_message = "Use a date like 2030-01-31."
  }
}

variable "write" {
  type        = bool
  description = "Also change data, not only read it."
  default     = false
}

variable "grants" {
  type        = list(object({ type = string, arn = string }))
  description = "The outputs \"access\" of the resources."
}
