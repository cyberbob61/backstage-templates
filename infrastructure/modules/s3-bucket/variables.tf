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

variable "versioning" {
  type        = bool
  description = "Keep old versions of changed and deleted files for 30 days."
  default     = true
}

variable "expire_days" {
  type        = number
  description = "Delete files after this many days. 0 keeps them forever."
  default     = 0
}
