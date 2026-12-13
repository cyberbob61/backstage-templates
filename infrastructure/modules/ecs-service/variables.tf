variable "name" {
  type        = string
  description = "Short name, without the environment. Also the first part of the address."
  validation {
    condition     = length(var.name) <= 20
    error_message = "Use at most 20 characters."
  }
}

variable "environment" {
  type = string
}

variable "owner" {
  type        = string
  description = "Team that owns the application."
}

variable "network" {
  type = object({ vpc_id = string, vpc_cidr = string, subnet_ids = list(string) })
}

variable "ecs" {
  type = object({
    cluster         = string
    load_balancer   = string
    domain          = string
    registry_secret = optional(string)
  })
  description = "Shared parts of the environment: names of the ECS cluster and of the load balancer, the domain, and the ARN of a secret with the login for a private registry."
}

variable "image" {
  type = string
}

variable "port" {
  type    = number
  default = 8080
}

variable "health_path" {
  type    = string
  default = "/healthz"
}

variable "size" {
  type    = string
  default = "small"
  validation {
    condition     = contains(["small", "medium", "large"], var.size)
    error_message = "Use small, medium or large."
  }
}

variable "restart" {
  type        = string
  description = "Any new value starts all copies again."
  default     = null
}

variable "max_replicas" {
  type    = number
  default = 3
}
