COMPOSE := docker compose -f compose/compose.yaml
CURL := curl -s -H 'Content-Type: application/json'

.PHONY: help init up down clean ps logs seed stats query

help:            ## 列出所有命令
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

init:            ## 生成 compose/.env（已存在则不覆盖）
	cp -n compose/.env.example compose/.env

up:              ## 构建镜像并启动 app + clickhouse
	$(COMPOSE) up -d --build

down:            ## 停止并删除容器（保留数据卷）
	$(COMPOSE) down

clean:           ## 停止并删除容器和数据卷
	$(COMPOSE) down -v

ps:              ## 查看容器状态
	$(COMPOSE) ps

logs:            ## 跟踪 app 日志
	$(COMPOSE) logs -f app

seed:            ## 写入 100 条示例事件
	@for i in $$(seq 1 100); do \
		$(CURL) -X POST localhost:8080/events \
			-d "{\"user_id\":$$((i % 10 + 1)),\"event\":\"click\",\"value\":$$i}"; \
	done; echo

stats:           ## 按天汇总（读物化视图）
	curl -s localhost:8080/stats/daily

query:           ## 直接查 ClickHouse 原始表
	$(COMPOSE) exec clickhouse clickhouse-client -q "SELECT count() FROM app.events"
