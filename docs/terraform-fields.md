# Terraform 字段字典（本项目全量）

> 本文把仓库里 `.tf` 文件用到的**每一个字段**逐个解释一遍：它属于哪一类、类型是什么、是不是必填、默认值、本项目的取值和它在工程里起的作用。
>
> 适用对象：`terraform/modules/{network,ec2_app}` 与 `terraform/envs/dev`。

## 怎么读这张字典

字段分三类，表格里的「来源」列会标明：

| 来源 | 含义 | 由谁定义 |
|---|---|---|
| **核心** | Terraform 语法自带的配置块字段 | Terraform 本体（不随云厂商变化） |
| **schema** | 某个资源/参数的类型、必填、默认值 | 对应 provider（本项目是 `hashicorp/aws`） |
| **元参数** | 对所有资源都生效的行为控制字段 | Terraform 本体 |

读法：`来源=schema` 表示「合法取值由 AWS provider 决定，写错会报 `Unsupported argument`」；`来源=核心` 表示「跟云无关，换任何 provider 都一样」。

---

## 1. 核心配置块

### 1.1 `terraform` 块

| 字段 | 类型 | 必填 | 本项目位置 | 作用 |
|---|---|---|---|---|
| `required_version` | 字符串（版本约束） | 否 | `envs/dev/main.tf` | 限制执行本配置的 Terraform 版本，防止队友用老版本跑出新行为 |
| `required_providers` | 映射 | 否 | `modules/*/main.tf`、`envs/dev/main.tf` | 声明依赖哪些 provider 插件、各自版本范围 |
| `backend` | 块 | 否 | `envs/dev/backend.tf` | 指定 state 存哪里 |

`required_version = ">= 1.6"` 的含义：低于 1.6 的 `terraform` 直接拒绝执行；`>=` 只是下限，没有上限。

### 1.2 `required_providers` 里的字段

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `source` | 字符串 | 是 | `hashicorp/aws` | 插件地址：`命名空间/插件名`，`terraform init` 按它去 registry 下载 |
| `version` | 字符串 | 否 | `~> 5.0` | 版本约束 |

版本约束写法对照：

| 写法 | 允许的版本 |
|---|---|
| `5.0` | 只允许 5.0 这一个 |
| `~> 5.0` | `>= 5.0, < 6.0`（本项目，锁主版本、放次版本） |
| `>= 5.0` | 5.0 及以上，不设上限 |

本项目实际锁定到 `v5.100.0`，记录在 `.terraform.lock.hcl`，所以不同机器 `init` 出来是同一个版本。

### 1.3 `backend "local"`

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `path` | 字符串 | 否 | `terraform.tfstate` | state 文件相对路径，默认就是当前目录的 `terraform.tfstate` |

本项目用本地后端，适合单人学习；`backend.tf` 里注释掉的 `backend "s3"` 块给出多人协作的写法（`bucket`、`key`、`region` 三个字段）。

### 1.4 `provider "aws"`

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `region` | 字符串 | 是（AWS provider 建议显式指定） | `var.region` → `ap-northeast-1` | 资源建在哪个区域；AMI、密钥对、可用区都与区域绑定 |

凭证（`access_key` / `secret_key`）本项目**不在代码里写**，走环境变量 `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` 或 `~/.aws/credentials`，避免密钥进 Git。

---

## 2. 变量与输出

### 2.1 `variable` 块

| 字段 | 类型 | 必填 | 本项目用法 | 作用 |
|---|---|---|---|---|
| `description` | 字符串 | 否 | 每个变量都写了 | 说明用途，`terraform plan` 交互提示和文档都会用到 |
| `type` | 类型表达式 | 否（省略默认 `any`） | `string` / `number` | 约束输入类型，传错类型直接报错 |
| `default` | 与 `type` 一致 | 否 | `network` 模块的 `cidr`、`app_port` 有默认；`ssh_cidr`、`ami` 等没有 | 有默认 = 可传可不传；无默认 = 调用方必须给，否则报 `No value for required variable` |

本项目**没用到**但值得知道的可选字段：`sensitive`（值在日志里打码，用于密码类）、`validation`（自定义校验块，如限制 CIDR 格式）、`nullable`（允许显式传 `null`）。

变量清单（全仓库共 12 个）：

| 变量 | 定义在 | 类型 | 有无默认 | 含义 |
|---|---|---|---|---|
| `cidr` | `modules/network` | string | `10.0.0.0/16` | VPC 网段 |
| `ssh_cidr` | `modules/network` | string | 无 | 允许 SSH 的来源网段 |
| `app_port` | `modules/network` | number | `8080` | 应用对外端口 |
| `name` | `modules/ec2_app` | string | 无 | 实例 Name 标签 |
| `ami` | `modules/ec2_app` | string | 无 | 系统镜像 ID |
| `instance_type` | `modules/ec2_app` | string | 无 | 实例规格 |
| `subnet_id` | `modules/ec2_app` | string | 无 | 部署到哪个子网（由 network 模块输出） |
| `security_group_id` | `modules/ec2_app` | string | 无 | 挂哪个安全组（由 network 模块输出） |
| `key_name` | `modules/ec2_app` | string | 无 | SSH 密钥对名称 |
| `region` | `envs/dev` | string | 无 | AWS 区域 |
| `ssh_cidr` / `ami` / `instance_type` / `key_name` | `envs/dev` | string | 无 | 环境层收集后传给模块 |

### 2.2 `output` 块

| 字段 | 类型 | 必填 | 本项目用法 | 作用 |
|---|---|---|---|---|
| `value` | 任意表达式 | 是 | `aws_subnet.public.id`、`module.app.public_ip` | 输出的实际值 |
| `description` | 字符串 | 否 | 未写 | 输出说明 |
| `sensitive` | 布尔 | 否 | 未写 | 输出含敏感信息时打码 |

输出清单：

| 输出 | 定义在 | 值 | 去向 |
|---|---|---|---|
| `vpc_id` | `modules/network` | `aws_vpc.this.id` | 外部可能用（本项目仅暴露） |
| `subnet_id` | `modules/network` | `aws_subnet.public.id` | 传给 `module.app` |
| `security_group_id` | `modules/network` | `aws_security_group.app.id` | 传给 `module.app` |
| `public_ip` | `modules/ec2_app` → `envs/dev` | `aws_instance.app.public_ip` | 填进 Ansible `inventory.ini` |
| `instance_id` | `modules/ec2_app` → `envs/dev` | `aws_instance.app.id` | 排查/资产管理 |

注意 `envs/dev/outputs.tf` 里是 `module.app.public_ip`——环境层只能通过模块出口取值，不能直接写 `aws_instance.app.public_ip`。

---

## 3. `module` 调用字段

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `source` | 字符串 | 是 | `../../modules/network`、`../../modules/ec2_app` | 模块目录路径（相对当前文件）；用 registry 模块时写 `hashicorp/xxx` 并配 `version` |
| 模块入参 | 与模块 `variables.tf` 同名 | 按模块定义 | `ssh_cidr = var.ssh_cidr`、`subnet_id = module.network.subnet_id` | 把值传进模块；参数名写错会报 `Unsupported argument` |
| `version` | 字符串 | 否（仅 registry 模块） | 未使用 | 锁定模块版本 |

本项目是**本地路径模块**，所以没有 `version` 字段；这也意味着模块改动立即生效，不需要 `init -upgrade`。

---

## 4. 资源字段（逐资源）

以下字段全部来自 AWS provider 的 schema。标注「必填（实践）」表示 schema 上可省略、但省略后行为不符合本项目意图。

### 4.1 `aws_vpc`（`modules/network/main.tf`）

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `cidr_block` | 字符串 | 是 | `var.cidr` → `10.0.0.0/16` | VPC 的 IPv4 网段，决定整个网络可用的地址空间 |
| `enable_dns_hostnames` | 布尔 | 否，默认 `false` | `true` | 给实例分配公网 DNS 名；不开则 `public_dns` 为空 |
| `tags` | 映射 | 否 | `{ Name = "iac-starter" }` | AWS 标签；`Name` 是控制台列表显示的那一列 |

### 4.2 `aws_internet_gateway`

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `vpc_id` | 字符串 | 是（实践） | `aws_vpc.this.id` | 网关挂在哪个 VPC；引用即依赖，Terraform 先建 VPC |
| `tags` | 映射 | 否 | `{ Name = "iac-starter" }` | 同上 |

### 4.3 `aws_subnet`

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `vpc_id` | 字符串 | 是（实践） | `aws_vpc.this.id` | 子网属于哪个 VPC |
| `cidr_block` | 字符串 | 是 | `cidrsubnet(var.cidr, 8, 1)` → `10.0.1.0/24` | 子网网段，必须在 VPC 网段之内且不与其他子网重叠 |
| `map_public_ip_on_launch` | 布尔 | 否，默认 `false` | `true` | 在此子网启动的实例自动分配公网 IP；不开则实例无法从公网访问 |
| `tags` | 映射 | 否 | `{ Name = "iac-starter-public" }` | 同上 |

**`cidrsubnet(prefix, newbits, netnum)` 三个参数**：

| 参数 | 本项目值 | 含义 |
|---|---|---|
| `prefix` | `var.cidr` = `10.0.0.0/16` | 基础网段 |
| `newbits` | `8` | 在 `/16` 后面再加 8 位，得到 `/24` |
| `netnum` | `1` | 取第几个 `/24` 块；`1` → 第三段为 1，即 `10.0.1.0/24` |

### 4.4 `aws_route_table` 与嵌套块 `route`

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `vpc_id` | 字符串 | 是 | `aws_vpc.this.id` | 路由表属于哪个 VPC |
| `route` | 块（可多个） | 否 | 一个 | 一条路由规则 |
| `tags` | 映射 | 否 | `{ Name = "iac-starter-public" }` | 同上 |

`route` 块字段：

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `cidr_block` | 字符串 | 是 | `0.0.0.0/0` | 目标网段，`0.0.0.0/0` 表示“所有出网流量” |
| `gateway_id` | 字符串 | 是（与 `nat_gateway_id` 等互斥） | `aws_internet_gateway.this.id` | 流量交给谁，这里是互联网网关 |

### 4.5 `aws_route_table_association`

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `subnet_id` | 字符串 | 是 | `aws_subnet.public.id` | 被关联的子网 |
| `route_table_id` | 字符串 | 是 | `aws_route_table.public.id` | 关联到哪张路由表；不关联则子网没有出网路由 |

### 4.6 `aws_security_group` 与嵌套块 `ingress` / `egress`

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `name` | 字符串 | 否（与 `name_prefix` 二选一） | `iac-starter-app` | 安全组名，同 VPC 内唯一 |
| `description` | 字符串 | 否 | `iac-starter: SSH + app` | 控制台显示的说明 |
| `vpc_id` | 字符串 | 是（实践） | `aws_vpc.this.id` | 安全组属于哪个 VPC |
| `ingress` | 块（可多个） | 否 | 两条 | 入站规则 |
| `egress` | 块（可多个） | 否 | 一条 | 出站规则 |
| `tags` | 映射 | 否 | `{ Name = "iac-starter-app" }` | 同上 |

`ingress` / `egress` 共用字段：

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `description` | 字符串 | 否 | `SSH` / `app` | 规则说明 |
| `from_port` | 数字 | 是 | `22` / `var.app_port` / `0` | 端口区间起点 |
| `to_port` | 数字 | 是 | 同 `from_port` / `0` | 端口区间终点；与起点相同表示单端口 |
| `protocol` | 字符串 | 是 | `tcp` / `-1` | 协议；`-1` = 所有协议（配合 `0-0` 表示全部端口） |
| `cidr_blocks` | 列表 | 是（与 `security_groups` 等互斥） | `[var.ssh_cidr]`、`["0.0.0.0/0"]` | 允许的来源/目标网段，**必须是列表** |

语义提醒：`egress` 里 `from_port=0, to_port=0, protocol="-1"` 是 AWS 表达“全部端口、全部协议”的固定写法，不是“端口 0”。

### 4.7 `aws_instance` 与嵌套块 `root_block_device`

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `ami` | 字符串 | 是（实践） | `var.ami` | 系统镜像 ID，与区域强绑定 |
| `instance_type` | 字符串 | 是（实践） | `var.instance_type` → `t3.micro` | 规格（CPU/内存档位） |
| `subnet_id` | 字符串 | 是（实践） | `module.network.subnet_id` | 放进哪个子网，决定可用区与公网可达性 |
| `vpc_security_group_ids` | 列表 | 否 | `[module.network.security_group_id]` | 挂载的安全组，**列表**，可挂多个 |
| `key_name` | 字符串 | 否 | `var.key_name` | SSH 密钥对名，必须已存在于该区域 |
| `root_block_device` | 块 | 否 | 一个 | 根磁盘配置 |
| `tags` | 映射 | 否 | `{ Name = var.name }` | 同上 |

`root_block_device` 字段：

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `volume_size` | 数字（GB） | 是（块内） | `20` | 根磁盘容量 |
| `volume_type` | 字符串 | 否 | `gp3` | 磁盘类型；gp3 比 gp2 基线 IOPS 更高、单价更低 |

本项目**刻意没用**的 `aws_instance` 字段：`user_data`（首次开机脚本）、`iam_instance_profile`（实例角色）、`associate_public_ip_address`（子网已开自动分配）。理由是机器内软件交给 Ansible，权限交给后续迭代。

---

## 5. 值从哪来（四种来源）

| 写法 | 例子 | 解析方式 |
|---|---|---|
| 字面量 | `from_port = 22`、`protocol = "tcp"` | 直接使用 |
| 变量 | `cidr_block = var.cidr` | 取当前模块 `variables.tf` 声明、由 `tfvars` 或调用方传入的值 |
| 资源属性 | `vpc_id = aws_vpc.this.id` | 取同模块某资源的属性，同时建立依赖边 |
| 模块输出 | `subnet_id = module.network.subnet_id` | 跨模块取值，只能走对方 `outputs.tf` 暴露的名字 |
| 函数 | `cidrsubnet(var.cidr, 8, 1)` | Terraform 内置函数，在 plan 阶段算成常量 |

---

## 6. 元参数（本项目未使用，但改代码时会遇到）

| 元参数 | 适用位置 | 作用 | 与谁互斥 |
|---|---|---|---|
| `count` | 任意资源/模块 | 复制 N 份，地址变 `xxx[0]` | `for_each` |
| `for_each` | 任意资源/模块 | 按 map/set 的键复制，地址变 `xxx["key"]` | `count` |
| `depends_on` | 资源/模块 | 强制顺序，不传数据 | — |
| `provider` | 资源/模块 | 指定用哪个 provider 实例（多账号/多区域） | — |
| `lifecycle` | 资源 | 控制替换与保护：`create_before_destroy`、`prevent_destroy`、`ignore_changes`、`replace_triggered_by` | — |

---

## 7. 字段速查（按出现位置）

| 位置 | 用到的字段 |
|---|---|
| `terraform` 块 | `required_version`、`required_providers`、`source`、`version` |
| `backend "local"` | `path` |
| `provider "aws"` | `region` |
| `variable` | `description`、`type`、`default` |
| `output` | `value` |
| `module` | `source` + 模块入参 |
| `aws_vpc` | `cidr_block`、`enable_dns_hostnames`、`tags` |
| `aws_internet_gateway` | `vpc_id`、`tags` |
| `aws_subnet` | `vpc_id`、`cidr_block`、`map_public_ip_on_launch`、`tags` |
| `aws_route_table` | `vpc_id`、`route{cidr_block, gateway_id}`、`tags` |
| `aws_route_table_association` | `subnet_id`、`route_table_id` |
| `aws_security_group` | `name`、`description`、`vpc_id`、`ingress{...}`、`egress{...}`、`tags` |
| `aws_instance` | `ami`、`instance_type`、`subnet_id`、`vpc_security_group_ids`、`key_name`、`root_block_device{volume_size, volume_type}`、`tags` |
| `tfvars` | `region`、`ssh_cidr`、`ami`、`instance_type`、`key_name` |

---

## 8. 自查字段的三条命令

```bash
# 1) 列出本仓库用到的所有字段名（行首缩进的 key = 资源属性；行首的块关键字单独看）
grep -rhoE '^[[:space:]]*[a-z_]+[[:space:]]*=' terraform --include='*.tf' | sed 's/ *=.*//' | tr -d ' ' | sort -u

# 2) 查某个资源类型到底支持哪些字段（比翻网页快，数据来自本地已下载的 provider）
terraform -chdir=terraform/envs/dev providers schema -json | python3 -c "
import json,sys
s=json.load(sys.stdin)['provider_schemas']['registry.terraform.io/hashicorp/aws']['resource_schemas']
print(sorted(s['aws_instance']['block']['attributes'].keys()))
"

# 3) 验证“字段名写错/类型写错”：validate 只做静态检查，不联网、不花钱
terraform -chdir=terraform/envs/dev validate
```
