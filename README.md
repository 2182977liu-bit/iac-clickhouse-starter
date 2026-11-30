# IaC + ClickHouse 入门项目

[![CI](https://github.com/2182977liu-bit/iac-clickhouse-starter/actions/workflows/ci.yml/badge.svg)](https://github.com/2182977liu-bit/iac-clickhouse-starter/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Version](https://img.shields.io/badge/version-1.0.0-blue.svg)](CHANGELOG.md)
[![ClickHouse](https://img.shields.io/badge/ClickHouse-24.8-ffcc01.svg)](https://clickhouse.com)

一个最小的“微服务 + ClickHouse”示例，用三种 IaC 工具分层管理：

| 层 | 目录 | 工具 | 管什么 |
|---|---|---|---|
| 应用怎么跑 | `compose/` | Docker Compose | 本机上一键起 app + ClickHouse |
| 造资源 | `terraform/` | Terraform | 云上的网络、安全组、服务器 |
| 机器内部装什么 | `ansible/` | Ansible | 装 Docker、分发 compose、启动服务 |

业务很简单：`app` 服务接收事件并写入 ClickHouse，ClickHouse 用物化视图按天预聚合。

```
curl POST /events ──► app ──► ClickHouse: app.events
                                   │ (物化视图)
                                   └──► app.events_daily ◄── curl GET /stats/daily
```

## 目录结构

```
.
├── app/                           # 微服务：事件上报 + 统计接口（FastAPI）
│   ├── Dockerfile
│   ├── main.py
│   └── requirements.txt
├── compose/
│   ├── compose.yaml               # app + clickhouse 两个服务
│   ├── .env.example               # 环境变量模板（复制为 .env，.env 不进 Git）
│   └── clickhouse/init.sql        # 首次启动自动建表、建物化视图
├── terraform/
│   ├── modules/
│   │   ├── network/               # VPC、子网、安全组
│   │   └── ec2_app/               # 一台跑 docker compose 的服务器
│   └── envs/
│       └── dev/                   # 开发环境：只负责给模块填参数
├── ansible/
│   ├── inventory.ini              # 服务器列表
│   └── playbook.yml               # 装 Docker → 复制 compose/app → 启动
├── Makefile                       # 常用命令入口
├── docs/                          # 字段字典（IaC 全量字段解释）
│   ├── README.md                  # 索引与覆盖范围
│   ├── terraform-fields.md
│   ├── compose-fields.md
│   ├── ansible-fields.md
│   └── pipeline-fields.md
└── .gitignore
```

## 文档

四份字段字典，覆盖仓库里所有 IaC 相关文件，每份都带「自查命令」用来验证没漏字段：

- [docs/README.md](docs/README.md)：索引与覆盖范围（哪层全量覆盖、哪层不在 IaC 范畴）
- [Terraform 字段字典](docs/terraform-fields.md)：核心块、变量/输出、模块入参、7 类 AWS 资源、嵌套块、元参数
- [Compose 字段字典](docs/compose-fields.md)：顶层字段、服务字段、`depends_on` 条件、`healthcheck`、`.env` 插值
- [Ansible 字段字典](docs/ansible-fields.md)：inventory、play、5 个模块字段、ansible-lint 硬约束
- [流水线字段字典](docs/pipeline-fields.md)：Makefile 变量与目标、GitHub Actions 的 `on`/`jobs`/`steps`/`if`

## 5 分钟跑起来（只需要 Docker）

```bash
make init     # 生成 compose/.env
make up       # 构建镜像并启动 app + clickhouse
make seed     # 写入 100 条示例事件
make stats    # 查看按天汇总
make query    # 直接查 ClickHouse 原始表
make down     # 停止（数据卷保留）
make clean    # 停止并删除数据
```

接口：

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/healthz` | 健康检查 |
| POST | `/events` | 上报事件，body：`{"user_id":1,"event":"click","value":9.5}` |
| GET | `/stats/daily?limit=30` | 按天汇总事件数和数值总和 |

服务地址：app 在 `http://localhost:8080`，ClickHouse HTTP 在 `8123`（学习用才暴露，生产不要对公网开）。

## v1.0 包含什么

- **三层 IaC**：Compose 管“应用怎么跑”、Terraform 管“云上造资源”、Ansible 管“机器内部装什么”，各自目录独立、互不耦合。
- **一条能跑的链路**：`POST /events` 写入 ClickHouse，物化视图按天预聚合，`GET /stats/daily` 读汇总。
- **5 个 CI job**：四个静态校验 + 一个真正拉起容器的端到端冒烟，见下文「质量与验证」。
- **MIT 许可证**：可自由 fork、修改、商用，保留版权声明即可。

## 每一层怎么用

### 1. Docker Compose（先学这个）

`compose/compose.yaml` 描述两个服务。要点：

- app 通过服务名访问数据库：`http://clickhouse:8123`，走容器内网。
- ClickHouse 的 `init.sql` 挂在 `/docker-entrypoint-initdb.d/`，**只在数据目录为空的首次启动执行**。
- app 用 `depends_on: condition: service_healthy` 等 ClickHouse 真正可用才启动。
- ClickHouse 健康检查用镜像自带的 `clickhouse-client --query "SELECT 1"`，不赌镜像里有没有 `wget`。
- 账号密码走 `.env`（`make init` 从 `.env.example` 生成），不写进 compose 文件；compose 用 `${CH_USER:?}` 语法，缺变量会直接报错并提示先 `make init`。

<aside>
⚠️ 不要用 `default` 用户。官方镜像在 `CLICKHOUSE_USER=default` 且密码为空时，entrypoint 会打印
`disabling network access for user 'default'`，容器内 localhost 自测是通的，但 app 容器跨网络连接会拿到
`Code: 516. Authentication failed`。`.env.example` 默认给的是专用账号 `app`，照着用就不会踩这个坑。
</aside>

### 2. Terraform（管云资源）

```bash
cd terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars   # 填 ssh_cidr / ami / key_name
terraform init
terraform plan
terraform apply      # 输出 public_ip
```

结构约定：

- `modules/` 只写“能力”，不认识环境。
- `envs/<环境>/` 只负责填参数，一个环境一个目录，state 互相隔离。
- 示例用的是 AWS，换云只需替换 provider 和资源，目录结构不变。

### 3. Ansible（管服务器内部）

```bash
cd ansible
# 把 inventory.ini 里的 IP 换成 terraform 输出的 public_ip
ansible-playbook -i inventory.ini playbook.yml
```

playbook 做三件事：装 Docker → 复制 `compose/` 和 `app/` → 在服务器上 `docker compose up -d --build`。

### 完整链路

```
terraform apply  →  造出服务器
ansible-playbook →  装好环境并启动服务
改代码后         →  再跑一次 playbook 即可发布
```

## 建议学习顺序

1. 只跑 `compose/`，改 `init.sql` 加一张表，理解 ClickHouse 的 `MergeTree`、`ORDER BY`、物化视图。
2. 给 `app` 加一个接口，比如“某用户最近 N 条事件”。
3. 写 `terraform/`，在云上造一台机器，用 `plan` 看懂 diff。
4. 写 `ansible/`，把本机跑通的 compose 部署到那台机器上。
5. 给 `terraform/envs/` 加一个 `prod/`，体会“模块复用、环境只填参数”。

## 说明

- `compose/` 和 `app/` 是为了在本机直接跑通而写的。
- `terraform/` 和 `ansible/` 是结构模板，示例云为 AWS、目标系统为 Ubuntu 24.04，使用前按你的云和系统调整。
- 生产环境注意事项：ClickHouse 端口不对公网开放、密码放密钥管理、`.env` 与 `*.tfstate` 不进 Git。

## 质量与验证

每次 push 到 `main` 或提 PR 都会跑 `.github/workflows/ci.yml`，共 5 个 job：

| Job | 验证什么 |
|---|---|
| 校验 Compose | `docker compose config` 能解析，变量缺失会在这里暴露 |
| 校验 app 代码 | `compileall` 语法 + `ruff` 静态检查 |
| 校验 Terraform | `fmt -check` 格式 + `init -backend=false` + `validate` 语法 |
| 校验 Ansible | `--syntax-check` + `ansible-lint`（production profile） |
| 端到端冒烟 | 真的 `docker compose up`：等两个容器 healthy → 打 `/healthz` → 写 100 条事件 → 断言 `/stats/daily` 汇总为 100 |

端到端冒烟等于把下面这段“5 分钟跑起来”在 CI 里完整执行了一遍，所以 1.0 的“能跑”是每次提交都被验证的，而不是一次性手测。

### 已知限制

- `terraform/` 与 `ansible/` 只做过静态校验，还没有在真实云账号上 `apply` 过；CI 不联网造资源。
- 只有 `dev` 一个环境，`prod` 环境与远端 state（S3）留作练习。
- 单机 ClickHouse、无副本无备份，定位是教学示例，不要直接用于生产。

## 许可证

[MIT](LICENSE) © 2026 qingsong

