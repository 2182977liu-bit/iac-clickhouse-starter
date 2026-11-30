# 字段字典索引

本目录把仓库里**所有 IaC 相关文件**用到的字段逐个解释了一遍，按四个文件分层，每个文件独立成篇：

| 文档 | 覆盖文件 | 内容 |
|---|---|---|
| [terraform-fields.md](terraform-fields.md) | `terraform/**/*.tf`、`terraform/envs/dev/terraform.tfvars.example` | 核心块（`terraform`/`backend`/`provider`）、变量与输出、`module` 入参、7 类 AWS 资源属性、嵌套块（`ingress`/`egress`/`route`/`root_block_device`）、元参数、四种值来源 |
| [compose-fields.md](compose-fields.md) | `compose/compose.yaml`、`compose/.env.example` | 顶层 `services`/`volumes`、服务字段（`build`/`image`/`ports`/`environment`/`depends_on`/`healthcheck`/`volumes`/`ulimits`/`restart`）、`.env` 插值语法 |
| [ansible-fields.md](ansible-fields.md) | `ansible/inventory.ini`、`ansible/playbook.yml` | inventory 主机与主机变量、play 字段（`hosts`/`become`/`vars`）、5 个模块的字段、ansible-lint 强制规则 |
| [pipeline-fields.md](pipeline-fields.md) | `Makefile`、`.github/workflows/ci.yml` | Make 变量/`.PHONY`/目标/`## ` 帮助约定/`$$` 转义；Actions 的 `on`/`permissions`/`jobs`/`steps`/`if` |

## 覆盖范围

| 层 | 是否全部覆盖 | 说明 |
|---|---|---|
| Terraform | 是 | 仓库里出现的每个字段都有条目；未使用但常见的字段（`count`/`for_each`/`lifecycle` 等）单独标注为“未使用” |
| Docker Compose | 是 | 两个服务的全部字段 + `.env` 变量 |
| Ansible | 是 | inventory、play、每个 task 的模块字段与参数 |
| Makefile / CI | 是 | 全部目标与全部 step 字段 |
| **未覆盖** | — | `app/main.py` 的代码与接口参数（属于应用代码，不是 IaC）；`compose/clickhouse/init.sql` 的 DDL 字段（属于数据模型）；`terraform.tfstate` 内部结构（自动生成，不应手改）；`.gitignore` 语法 |

## 怎么保证“不漏字段”

四份文档都带一节「自查命令」，用同一种思路验证：

1. 从文件里**机械提取**字段名（`grep` 行首的 `key =` / YAML 键 / Make 目标），而不是凭记忆列；
2. 和**权威 schema** 对照（Terraform 用 `providers schema -json`，Compose 用 `docker compose config`，Ansible 用 `ansible-lint`）；
3. 用**校验命令**兜底（`terraform validate` / `compose config` / `--syntax-check`），字段写错时校验会直接失败。

新增文件时按同样流程补一篇，并在本索引里加一行。
