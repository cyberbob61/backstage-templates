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

variable "single_page" {
  type        = bool
  description = "Answer unknown addresses with index.html, for apps that handle addresses in the browser."
  default     = false
}

variable "repository" {
  type        = string
  description = "GitHub repository that may upload files from its main branch, for example acme/docs."
  validation {
    condition     = can(regex("^[\\w.-]+/[\\w.-]+$", var.repository))
    error_message = "Use the form organization/repository."
  }
}
