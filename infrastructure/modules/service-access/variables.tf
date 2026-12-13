variable "environment" {
  type = string
}

variable "owner" {
  type        = string
  description = "Team that owns the application."
}

variable "cluster" {
  type        = string
  description = "Name of the EKS cluster. It needs the Pod Identity Agent add-on."
  default     = null
}

variable "namespace" {
  type    = string
  default = null
}

variable "role" {
  type        = string
  description = "Role of an application in ECS or Lambda. Applications in Kubernetes do not need it, they get a new role."
  default     = null
  validation {
    condition     = (var.role == null) == (var.cluster != null && var.namespace != null)
    error_message = "Set either the role, or the cluster and the namespace."
  }
}

variable "application" {
  type        = string
  description = "Name of the application, its service account has the same name."
}

variable "until" {
  type        = string
  description = "The access ends at this time, for example 2030-01-31T23:59:59Z. Without it there is no end."
  default     = null
}

variable "write" {
  type        = bool
  description = "Also change data, not only read it."
  default     = false
}

variable "grants" {
  type        = list(object({ type = string, arn = string }))
  description = "The outputs \"access\" of the resources."
  validation {
    condition     = length(var.grants) > 0
    error_message = "Choose at least one resource."
  }
  validation {
    condition     = alltrue([for g in var.grants : contains(["s3-bucket", "sqs-queue", "dynamodb-table", "secret"], g.type)])
    error_message = "Unknown type of resource."
  }
}
