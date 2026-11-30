# Docker Compose 字段字典

> 对应文件：`compose/compose.yaml`、`compose/.env.example`。Compose 用 YAML 写，字段合法性由 **Compose Specification** 校验，`docker compose config` 就是对它的校验。

## 1. 顶层字段

| 字段 | 类型 | 必填 | 本项目 | 作用 |
|---|---|---|---|---|
| `services` | 映射 | 是 | 两个：`app`、`clickhouse` | 定义所有容器；键名就是服务名，容器之间用服务名互相访问 |
| `volumes` | 映射 | 否 | `ch_data` | 声明命名卷；只声明不定义，路径由 Docker 管理 |
| `networks` | 映射 | 否 | 未使用 | 自定义网络；不写则所有服务自动加入同一个默认网络 |
| `version` | 字符串 | 否（已废弃） | 未写 | Compose v2 不再需要，写了会有警告 |

## 2. 服务字段（`services.<名字>` 下）

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `build` | 映射 | 与 `image` 二选一（`app` 两个都用了） | `{ context: ../app }` | 用 Dockerfile 现构建镜像；`context` 是构建上下文目录，相对 compose 文件 |
| `image` | 字符串 | 与 `build` 二选一 | `iac-starter/app:latest`、`clickhouse/clickhouse-server:24.8` | 镜像名:标签；配合 `build` 时表示“构建出来的镜像叫什么” |
| `container_name` | 字符串 | 否 | `iac-starter-app`、`iac-starter-clickhouse` | 固定容器名，方便 `docker inspect` / `docker logs`；**与扩缩容冲突**，要 `--scale` 就别写 |
| `ports` | 列表 | 否 | `"8080:8080"`、`"8123:8123"` | 端口映射，短语法 `宿主:容器`；只映射 8123 是因为学习用，9000 原生协议不外露 |
| `environment` | 映射或列表 | 否 | 两个服务都用了 | 容器内环境变量，键值对形式 |
| `depends_on` | 映射 | 否 | `clickhouse: { condition: service_healthy }` | 启动顺序依赖；长语法可写条件 |
| `healthcheck` | 映射 | 否 | 两个服务都用了 | 健康检查，决定容器状态是 `starting/healthy/unhealthy` |
| `volumes` | 列表 | 否 | 命名卷 + 只读绑定挂载 | 挂载宿主目录/卷到容器路径 |
| `ulimits` | 映射 | 否 | `nofile: 262144` | 容器内资源限制，ClickHouse 需要较大文件句柄 |
| `restart` | 字符串 | 否 | `unless-stopped` | 重启策略：`no` / `always` / `on-failure` / `unless-stopped` |

### 2.1 `environment` 的三种写法

```yaml
environment:
  CH_HOST: clickhouse                  # ① 直接写字面量
  CH_USER: ${CH_USER:?缺少 CH_USER}    # ② 从 .env / shell 插值，缺失时报错并打印提示
  CH_PASSWORD: ${CH_PASSWORD:-}        # ③ 有默认值（本项目未用，改用 :? 强制要求）
```

| 写法 | 含义 |
|---|---|
| `KEY: value` | 固定值 |
| `${VAR}` / `${VAR:-默认}` | 取 `.env` 或 shell 变量，缺失时用默认 |
| `${VAR:?提示}` | 变量缺失或为空时，`docker compose` 直接失败并输出提示（本项目用它防止忘跑 `make init`） |

本项目 `.env` 里的两个键 `CH_USER`、`CH_PASSWORD` 同时喂给 app 和 ClickHouse，保证两边账号密码一致；`CLICKHOUSE_*` 是**官方 ClickHouse 镜像的 entrypoint 读的变量**，不是 Compose 规范字段。

### 2.2 `depends_on` 的两种写法

| 写法 | 效果 |
|---|---|
| `depends_on: [clickhouse]` | 只保证启动顺序，不等健康 |
| `depends_on: { clickhouse: { condition: service_healthy } }` | 等对方健康检查通过再启动（本项目用这个） |

三个可用条件：`service_started`、`service_healthy`、`service_completed_successfully`。

### 2.3 `healthcheck` 字段

| 字段 | 类型 | 本项目值 | 作用 |
|---|---|---|---|
| `test` | 列表或字符串 | `["CMD", "python", "-c", "..."]`、`["CMD", "clickhouse-client", "--query", "SELECT 1"]` | 探活命令；`CMD` 直接执行，`CMD-SHELL` 走 shell，`NONE` 关闭检查 |
| `interval` | 时长 | `10s` / `5s` | 两次检查间隔 |
| `timeout` | 时长 | `3s` | 单次检查超时，超时算失败 |
| `retries` | 数字 | `5` / `20` | 连续失败多少次才标记 unhealthy |
| `start_period` | 时长 | 未用 | 启动宽限期，期内失败不计入 retries |

注意 `test` 用 `CMD` 时**不经过 shell**，所以不能写 `curl ... && echo ok` 这种 shell 语法；ClickHouse 的健康检查故意用镜像自带的 `clickhouse-client`，不依赖 wget。

### 2.4 `volumes` 的两种来源

| 写法 | 类型 | 本项目 |
|---|---|---|
| `ch_data:/var/lib/clickhouse` | 命名卷（Docker 管理，`down -v` 才删） | 保留数据 |
| `./clickhouse/init.sql:/docker-entrypoint-initdb.d/init.sql:ro` | 绑定挂载（宿主文件），`:ro` 只读 | 首次启动建表 |

## 3. `.env.example` 字段

| 键 | 本项目值 | 被谁读 |
|---|---|---|
| `CH_USER` | `app` | compose 插值 → app 的 `CH_USER`、ClickHouse 的 `CLICKHOUSE_USER` |
| `CH_PASSWORD` | `local_dev_password` | 同上 → `CH_PASSWORD` / `CLICKHOUSE_PASSWORD` |

不要用 `default` 用户：官方镜像在 `CLICKHOUSE_USER=default` 且密码为空时会禁用 default 的远程访问，app 会拿到 `Code: 516 Authentication failed`（v1.0.0 已修）。

## 4. 自查命令

```bash
# 1) 只做解析校验：不启动容器，能查出 YAML 语法、字段名、变量缺失问题
docker compose -f compose/compose.yaml config --quiet

# 2) 打印“插值后的最终配置”：确认 ${CH_USER:?} 真的被替换成了 .env 里的值
docker compose -f compose/compose.yaml config

# 3) 看容器健康状态的原始字段（健康检查到底怎么判的）
docker inspect -f '{{json .State.Health}}' iac-starter-app
```
