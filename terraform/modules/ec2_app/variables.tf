variable "name" {
  description = "实例名称"
  type        = string
}

variable "ami" {
  description = "系统镜像 ID，如 Ubuntu 24.04"
  type        = string
}

variable "instance_type" {
  description = "实例规格"
  type        = string
}

variable "subnet_id" {
  type = string
}

variable "security_group_id" {
  type = string
}

variable "key_name" {
  description = "SSH 密钥对名称"
  type        = string
}
