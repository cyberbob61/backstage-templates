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

variable "fifo" {
  type        = bool
  description = "Keep the order of messages and drop duplicates."
  default     = false
}

variable "processing_seconds" {
  type        = number
  description = "How long a consumer may work on a message before others see it again."
  default     = 30
}

variable "max_attempts" {
  type        = number
  description = "After this many failed attempts a message goes to the dead-letter queue."
  default     = 5
}
