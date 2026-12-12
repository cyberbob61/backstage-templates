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
  description = "Team that owns the resource."
}

variable "language" {
  type = string
  validation {
    condition     = contains(["node", "python"], var.language)
    error_message = "Use node or python."
  }
}

variable "size" {
  type    = string
  default = "small"
  validation {
    condition     = contains(["small", "medium", "large"], var.size)
    error_message = "Use small, medium or large."
  }
}

variable "repository" {
  type        = string
  description = "GitHub repository that may update the code from its main branch, for example acme/orders."
  validation {
    condition     = can(regex("^[\\w.-]+/[\\w.-]+$", var.repository))
    error_message = "Use the form organization/repository."
  }
}

variable "network" {
  type        = object({ vpc_id = string, vpc_cidr = string, subnet_ids = list(string) })
  description = "Private network, only for functions that use a database or a cache. Without a NAT gateway such a function cannot reach the internet."
  default     = null
}
