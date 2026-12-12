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

variable "key" {
  type        = string
  description = "Attribute that identifies an item, a string."
}

variable "sort_key" {
  type        = string
  description = "Second part of the key, a string. Empty if one attribute is enough."
  default     = ""
}

variable "expire_attribute" {
  type        = string
  description = "Attribute with the time after which an item is deleted. Empty keeps items forever."
  default     = ""
}
