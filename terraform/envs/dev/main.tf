terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

variable "region" {
  type = string
}

variable "ssh_cidr" {
  description = "允许 SSH 的来源网段"
  type        = string
}

variable "ami" {
  type = string
}

variable "instance_type" {
  type = string
}

variable "key_name" {
  type = string
}

# 开发环境只负责给模块填参数，不在这里写资源
module "network" {
  source   = "../../modules/network"
  ssh_cidr = var.ssh_cidr
}

module "app" {
  source            = "../../modules/ec2_app"
  name              = "iac-starter-dev"
  ami               = var.ami
  instance_type     = var.instance_type
  subnet_id         = module.network.subnet_id
  security_group_id = module.network.security_group_id
  key_name          = var.key_name
}
