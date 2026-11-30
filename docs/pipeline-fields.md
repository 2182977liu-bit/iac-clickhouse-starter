# 流水线字段字典（Makefile + GitHub Actions）

> 对应文件：`Makefile`、`.github/workflows/ci.yml`。这两个文件不是 IaC 的“基础设施描述”，而是把前面几层串起来的**操作入口**和**质量门禁**。

## 1. Makefile 字段

```makefile
COMPOSE := docker compose -f compose/compose.yaml
CURL := curl -s -H 'Content-Type: application/json'

.PHONY: help init up down clean ps logs seed stats query
```

| 字段 | 写法 | 作用 | 本项目值 |
|---|---|---|---|
| 变量赋值 | `:=` | **立即展开**：定义时就把右边算好，后续改环境变量不影响 | `COMPOSE`、`CURL` 两个 |
| 变量赋值 | `=` | 递归展开：每次使用时才算，容易踩“变量覆盖”坑，本项目没用 | — |
| `$(变量)` | 引用 | 展开变量 | `$(COMPOSE)`、`$(MAKEFILE_LIST)` |
| `.PHONY` | 特殊目标 | 声明“这些不是文件名”，避免目录里有同名文件时目标被跳过 | 9 个目标全部声明 |
| 目标 | `名字:` | 一条可执行任务 | `help/init/up/down/clean/ps/logs/seed/stats/query` |
| 依赖 | `名字: 依赖` | 先跑依赖再跑本体，本项目全部无依赖 | — |
| 命令 | 行首 **Tab** | 真正执行的 shell 命令，空格缩进会报 `missing separator` | 每个目标 1~3 行 |
| `@` 前缀 | `@grep ...` | 执行时不回显这条命令本身，只显示结果 | `help`、`seed` 用了 |
| `$$` | `$$i`、`$$(seq 1 100)` | 转义成 shell 的 `$`，Make 自己的变量才用 `$(...)` | `seed` 的循环 |
| `## ` 注释 | `up: ## 构建镜像并启动` | `help` 目标靠它生成帮助文本，格式必须严格是 `目标: ## 说明` | 9 条全部写了 |

各目标的作用：

| 目标 | 实际命令 | 验证/产出 |
|---|---|---|
| `make help` | `grep` 提取全部 `## ` 注释 | 命令清单 |
| `make init` | `cp -n compose/.env.example compose/.env` | 生成 `.env`；`-n` = 已存在不覆盖 |
| `make up` | `docker compose up -d --build` | 构建并后台启动两个容器 |
| `make ps` | `docker compose ps` | 容器状态（是否 healthy） |
| `make logs` | `docker compose logs -f app` | 持续跟踪 app 日志 |
| `make seed` | 循环 `curl POST /events` 100 次 | 造测试数据 |
| `make stats` | `curl /stats/daily` | 读物化视图汇总 |
| `make query` | `docker compose exec clickhouse clickhouse-client -q ...` | 直查原始表行数 |
| `make down` | `docker compose down` | 停容器，保留数据卷 |
| `make clean` | `docker compose down -v` | 连数据卷一起删（改 `init.sql` 后必须用它） |

## 2. GitHub Actions 字段

```yaml
name: CI
on:
  push:
    branches: [main]
  pull_request:
  workflow_dispatch:
permissions:
  contents: read
```

### 2.1 顶层字段

| 字段 | 类型 | 本项目值 | 作用 |
|---|---|---|---|
| `name` | 字符串 | `CI` | 工作流名字，Actions 页面和徽章显示的就是它 |
| `on` | 映射/列表 | 三种触发 | 触发条件 |
| `on.push.branches` | 列表 | `[main]` | 只在推 main 时跑，避免每个特性分支都触发 |
| `on.pull_request` | 空映射 | 任意 PR | 提 PR 时跑 |
| `on.workflow_dispatch` | 空映射 | 无参数 | 允许在网页上手动点“Run workflow” |
| `permissions` | 映射 | `contents: read` | 收紧 GITHUB_TOKEN 权限，只读仓库内容（最小权限原则） |
| `jobs` | 映射 | 5 个 | 每个键是一个并行运行的 job |

### 2.2 job 字段（`jobs.<id>`）

| 字段 | 类型 | 本项目值 | 作用 |
|---|---|---|---|
| `name` | 字符串 | `校验 Compose` 等中文名 | 页面上显示的 job 名，不影响逻辑 |
| `runs-on` | 字符串 | `ubuntu-latest` | 运行环境；有 Docker、terraform CLI 可装 |
| `timeout-minutes` | 数字 | 仅冒烟 job：`20` | 超时强杀，防止卡死的构建一直烧额度 |
| `defaults.run.working-directory` | 字符串 | Terraform job：`terraform/envs/dev` | 该 job 所有 `run` 的默认工作目录 |
| `steps` | 列表 | 每 job 若干 | 步骤，按顺序执行，任一失败则 job 失败 |

### 2.3 step 字段（`jobs.<id>.steps[]`）

| 字段 | 类型 | 本项目用法 | 作用 |
|---|---|---|---|
| `name` | 字符串 | 每步都有中文名 | 日志里的步骤名 |
| `uses` | 字符串 | `actions/checkout@v4`、`actions/setup-python@v5`、`hashicorp/setup-terraform@v3` | 调用现成 Action；`@v4` 是版本，**不要用 `@main`** |
| `with` | 映射 | `python-version: "3.12"`、`terraform_version: "1.9.8"` | 传给该 Action 的入参 |
| `run` | 字符串 | `docker compose ...`、`terraform validate` | 执行 shell 命令，多行用 `|` |
| `if` | 表达式 | `failure()`、`always()` | 条件执行：失败时打日志、结束时必清理 |

**`if` 的两个常用条件**：

- `if: failure()` → 前面步骤失败才执行（本项目用来 `docker compose logs` 打印失败现场）；
- `if: always()` → 无论成败都执行（本项目用来 `down -v` 释放 Runner 资源）。

### 2.4 五个 job 的分工

| job id | 依赖环境 | 校验对象 | 失败说明 |
|---|---|---|---|
| `compose-config` | Runner 自带 Docker | `docker compose config` | YAML/字段/变量错误 |
| `python-check` | setup-python + pip | `compileall` + `ruff` | 语法或风格问题 |
| `terraform-check` | setup-terraform | `fmt -check` + `init -backend=false` + `validate` | 格式、provider 版本、字段名 |
| `ansible-check` | pip 装 ansible-core/ansible-lint | `--syntax-check` + lint | 模块名、权限、幂等 |
| `smoke` | Docker + 真实容器 | 起服务 → 写 100 条 → 断言汇总 100 | 真正的运行时问题 |

`@v4` 这类版本号是 Action 的发布 tag；升级时改这里，而不是改命令。

## 3. 自查命令

```bash
# 1) 列出 Makefile 里定义的全部目标（-p 打印数据库，过滤出目标名）
make -p 2>/dev/null | grep -E '^[a-z-]+:' | head

# 2) 预演某个目标要执行什么命令，不真正执行（-n = dry run）
make -n up

# 3) 校验工作流 YAML 至少能被解析（GitHub 侧还有 schema 校验，本地只能查语法）
python3 -c "import yaml;list(yaml.safe_load_all(open('.github/workflows/ci.yml')));print('YAML OK')"

# 4) 本地复现 CI 的关键一条：Compose 配置校验（需先有 compose/.env）
cp compose/.env.example compose/.env && docker compose -f compose/compose.yaml config --quiet
```
