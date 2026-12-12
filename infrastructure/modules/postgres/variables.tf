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

variable "size" {
  type    = string
  default = "small"
  validation {
    condition     = contains(["small", "medium", "large"], var.size)
    error_message = "Use small, medium or large."
  }
}

variable "engine_version" {
  type        = string
  description = "Major version. Minor updates are installed automatically."
  default     = "18"
}

variable "network" {
  type = object({
    vpc_id     = string
    vpc_cidr   = string
    subnet_ids = list(string)
  })
}
