# 学习阶段先用本地 state；多人协作或生产环境改为远端后端，例如：
#
# terraform {
#   backend "s3" {
#     bucket = "your-terraform-state"
#     key    = "iac-starter/dev/terraform.tfstate"
#     region = "ap-northeast-1"
#   }
# }
terraform {
  backend "local" {
    path = "terraform.tfstate"
  }
}
