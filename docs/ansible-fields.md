# Ansible 字段字典

> 对应文件：`ansible/inventory.ini`、`ansible/playbook.yml`。字段分两层：**inventory（连哪台机器）** 和 **playbook（在机器上做什么）**。

## 1. inventory.ini 字段

```ini
[iac_starter]
203.0.113.10 ansible_user=ubuntu
```

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `[iac_starter]` | 组名（INI 段） | 是 | `iac_starter` | 主机分组；playbook 里 `hosts: iac_starter` 就是匹配这个组 |
| 主机地址 | 字符串 | 是 | `203.0.113.10` | 直接写 IP 或域名；要用别名时改写成 `别名 ansible_host=真实IP` |
| `ansible_user` | 主机变量 | 否（默认用当前用户） | `ubuntu` | SSH 登录用户；AWS Ubuntu AMI 默认用户是 `ubuntu` |
| `ansible_port` | 主机变量 | 否（默认 22） | 未写 | SSH 端口 |
| `ansible_connection` | 主机变量 | 否（默认 `ssh`） | 未写 | 连接方式，本地调试可用 `local` |

`203.0.113.10` 是 RFC 5737 的文档专用地址，**必须换成 `terraform apply` 输出的 `public_ip`**，否则 playbook 连的是不存在的机器。

## 2. play 级字段

| 字段 | 类型 | 必填 | 本项目值 | 作用 |
|---|---|---|---|---|
| `name` | 字符串 | 否（但强烈建议） | `部署 iac-clickhouse-starter` | play 的显示名，输出日志里就是这一行 |
| `hosts` | 字符串 | 是 | `iac_starter` | 目标主机匹配模式，对应 inventory 的组名 |
| `become` | 布尔 | 否，默认 `false` | `true` | 提权执行（等同 sudo）；装 Docker 必须开 |
| `vars` | 映射 | 否 | `app_dir: /opt/iac-starter` | play 级变量，整个 play 内的 task 都能用 `{{ app_dir }}` 引用 |

本项目**未用**但常见的 play 字段：`become_user`（默认 root）、`gather_facts`（是否收集主机信息）、`serial`（分批执行比例）、`roles`（角色列表）。

## 3. task 字段（每个 `- name:` 下面的那一项）

| 字段 | 类型 | 作用 | 本项目用法 |
|---|---|---|---|
| `name` | 字符串 | 任务显示名，日志里一行一条 | 每个 task 都写了，便于定位失败步骤 |
| 模块名 | 键 | 真正执行的动作 | 全部用 FQCN：`ansible.builtin.apt` / `file` / `copy` / `command` / `debug` |
| 模块参数 | 映射 | 传给模块的字段 | 见下面各模块表 |
| `args` | 映射 | 与模块并列的补充参数 | `command` 用 `args: { chdir: ... }` 指定工作目录 |
| `register` | 字符串 | 把执行结果存进变量 | `compose_up`、`compose_ps` |
| `changed_when` | 表达式 | 判定这次执行算不算“发生变化” | 用输出里是否出现 `Started/Recreated/Built` 判断，实现幂等 |

### 3.1 `ansible.builtin.apt`

| 字段 | 类型 | 本项目值 | 作用 |
|---|---|---|---|
| `name` | 字符串或列表 | `docker.io`、`docker-compose-v2` | 要安装的包名，列表表示一次装多个 |
| `state` | 字符串 | `present` | `present` 装、`absent` 卸、`latest` 升到最新 |
| `update_cache` | 布尔 | `true` | 安装前执行 `apt-get update` |
| `cache_valid_time` | 数字（秒） | `3600` | 缓存 1 小时内有效就不再 update，避免重复跑时每次都联网 |

### 3.2 `ansible.builtin.file`

| 字段 | 类型 | 本项目值 | 作用 |
|---|---|---|---|
| `path` | 字符串 | `{{ app_dir }}` | 目标路径 |
| `state` | 字符串 | `directory` | `directory` 建目录、`absent` 删、`touch` 建空文件 |
| `mode` | 字符串（八进制） | `"0755"` | 权限；必须带引号，否则 YAML 会当成十进制数 |

### 3.3 `ansible.builtin.copy`

| 字段 | 类型 | 本项目值 | 作用 |
|---|---|---|---|
| `src` | 字符串 | `../app/`、`../compose/` | 本地源路径，相对 playbook 所在目录；结尾 `/` 表示复制目录内容 |
| `dest` | 字符串 | `{{ app_dir }}/app` | 远端目标路径 |
| `mode` | 字符串 | `"0644"` | 复制出的文件权限 |
| `directory_mode` | 字符串 | `"0755"` | 递归复制时新建目录的权限（`mode` 不作用于目录） |

### 3.4 `ansible.builtin.command`

| 字段 | 类型 | 本项目值 | 作用 |
|---|---|---|---|
| 命令正文 | 字符串（自由格式） | `docker compose -f compose/compose.yaml up -d --build` | 在远端执行，**不经过 shell**，所以不能写 `|`、`&&`、变量展开 |
| `args.chdir` | 字符串 | `{{ app_dir }}` | 执行前切换工作目录，等价 `cd && 命令` |
| `register` | 字符串 | `compose_up` | 保存 `stdout/stderr/rc` 供后面判断 |
| `changed_when` | 表达式 | 见 playbook | `command` 无法判断幂等，必须手写，否则每次 `apply` 都报 changed |

### 3.5 `ansible.builtin.debug`

| 字段 | 类型 | 本项目值 | 作用 |
|---|---|---|---|
| `var` | 字符串 | `compose_ps.stdout_lines` | 直接打印变量，排障时看容器状态 |

## 4. ansible-lint 强制约束的字段规则

本项目的 playbook 要过 `ansible-lint` 的 **production profile**，因此有三条硬约束，写作时必须遵守：

| 规则 | 触发的写法错误 | 正确做法 |
|---|---|---|
| `fqcn` | 写 `apt:`、`copy:` | 写 `ansible.builtin.apt:` |
| `risky-file-permissions` | `copy` 不写 `mode` | 显式 `mode`（目录另加 `directory_mode`） |
| `no-changed-when` | `command` 不写 `changed_when` | 用 `register` + 表达式判定，或写明 `changed_when: false` |

## 5. 自查命令

```bash
# 1) 只解析不执行：能查 YAML 语法、模块名、变量引用，不连远端
ansible-playbook -i ansible/inventory.ini ansible/playbook.yml --syntax-check

# 2) 静态规范检查：fqcn / 权限 / 幂等三类问题在这里暴露（CI 里就是这条）
ansible-lint ansible/playbook.yml

# 3) 先干跑再落地：--check 不改远端，--diff 显示要改什么（首次连新机器建议先跑这个）
ansible-playbook -i ansible/inventory.ini ansible/playbook.yml --check --diff
```
