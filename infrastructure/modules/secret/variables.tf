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
