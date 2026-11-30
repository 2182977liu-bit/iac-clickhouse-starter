# 更新日志

所有值得注意的改动都会记录在这里。版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## v1.0.0 — 2026-11-30

首个正式版本：从“结构模板”升级为“有 CI 保障、可验证能跑”的入门项目。

### 新增

- `LICENSE`：MIT 许可证，仓库转为公开。
- `.github/workflows/ci.yml`：5 个 job
  - 校验 Compose（`docker compose config`）
  - 校验 app 代码（`compileall` + `ruff`）
  - 校验 Terraform（`fmt -check` + `init -backend=false` + `validate`）
  - 校验 Ansible（`--syntax-check` + `ansible-lint` production profile）
  - 端到端冒烟：真实启动 app + ClickHouse，写 100 条事件并断言 `/stats/daily` 汇总为 100
- `terraform/envs/dev/.terraform.lock.hcl`：锁定 AWS provider 版本（v5.100.0），保证不同机器 init 结果一致。
- `docs/`：IaC 全量字段字典，共四篇 + 索引（`docs/README.md`）
  - `docs/terraform-fields.md`：每个 `.tf` 字段的类型、必填、默认值、本项目取值与作用，含 `cidrsubnet`、`-1` 协议等易错语义
  - `docs/compose-fields.md`：Compose 顶层/服务字段、`depends_on` 条件、`healthcheck`、`.env` 插值
  - `docs/ansible-fields.md`：inventory、play、5 个模块字段与 ansible-lint 硬约束
  - `docs/pipeline-fields.md`：Makefile 变量/目标约定与 GitHub Actions 字段

- README：徽章、v1.0 内容清单、质量与验证、已知限制、许可证章节。

### 修复

- ClickHouse 健康检查从 `wget --spider` 改为 `clickhouse-client --query "SELECT 1"`。官方镜像不保证预装 wget，一旦缺失容器会长期 unhealthy，`app` 因 `service_healthy` 依赖永远起不来。
- 默认账号从 `default` 改为专用账号 `app`。官方镜像在 `CLICKHOUSE_USER=default` 且密码为空时会禁用 default 的远程访问，app 会以 `Code: 516 Authentication failed` 崩溃退出；同时 compose 改用 `${CH_USER:?...}` 强制要求 `.env`，缺变量时给出可执行的提示而不是连不上库。


### 改进

- Ansible playbook 通过 ansible-lint production profile：改用 FQCN（`ansible.builtin.*`）、给 `copy` 显式 `mode` / `directory_mode`、给 `docker compose up` 增加 `changed_when` 判定，重复执行不再每次都报 changed。

## v0.1.0 — 2026-11-29

初始骨架。

- `app/`：FastAPI 事件上报服务（`/healthz`、`POST /events`、`GET /stats/daily`）。
- `compose/`：app + ClickHouse 24.8，`init.sql` 建 MergeTree 表与 SummingMergeTree 物化视图。
- `terraform/`：`modules/network`、`modules/ec2_app` 与 `envs/dev`，AWS provider `~> 5.0`，本地 state。
- `ansible/`：inventory + playbook，装 Docker、分发代码、`docker compose up -d`。
- `Makefile`：`init / up / seed / stats / query / down / clean` 常用命令入口。
