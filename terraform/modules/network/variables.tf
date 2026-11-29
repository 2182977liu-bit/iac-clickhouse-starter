variable "cidr" {
  description = "VPC 网段"
  type        = string
  default     = "10.0.0.0/16"
}

variable "ssh_cidr" {
  description = "允许 SSH 的来源网段，建议填你自己的公网 IP/32"
  type        = string
}

variable "app_port" {
  description = "应用对外端口"
  type        = number
  default     = 8080
}
