"""最小的事件上报服务：把事件写入 ClickHouse，并提供统计接口。"""

import os
import time
from contextlib import asynccontextmanager
from datetime import UTC, datetime

import clickhouse_connect
from fastapi import FastAPI
from pydantic import BaseModel, Field

CH_HOST = os.getenv("CH_HOST", "localhost")
CH_PORT = int(os.getenv("CH_PORT", "8123"))
CH_DB = os.getenv("CH_DB", "app")
CH_USER = os.getenv("CH_USER", "default")
CH_PASSWORD = os.getenv("CH_PASSWORD", "")


def connect(retries: int = 30, delay: float = 2.0):
    """ClickHouse 首次启动较慢，带重试地建立连接。"""
    last_error = None
    for _ in range(retries):
        try:
            client = clickhouse_connect.get_client(
                host=CH_HOST,
                port=CH_PORT,
                database=CH_DB,
                username=CH_USER,
                password=CH_PASSWORD,
            )
            client.ping()
            return client
        except Exception as exc:  # noqa: BLE001 —— 连接阶段任何异常都应重试
            last_error = exc
            time.sleep(delay)
    raise RuntimeError(f"无法连接 ClickHouse {CH_HOST}:{CH_PORT}") from last_error


@asynccontextmanager
async def lifespan(application: FastAPI):
    application.state.ch = connect()
    yield


app = FastAPI(title="iac-clickhouse-starter", lifespan=lifespan)


class EventIn(BaseModel):
    user_id: int = Field(gt=0)
    event: str = Field(min_length=1, max_length=64)
    value: float = 0.0


@app.get("/healthz")
def healthz():
    return {"status": "ok"}


@app.post("/events", status_code=202)
def create_event(body: EventIn):
    now = datetime.now(UTC).replace(tzinfo=None)
    # 生产上应攒批写入；这里开启 async_insert，由服务端合并后再落盘
    app.state.ch.insert(
        "events",
        [(now, body.user_id, body.event, body.value)],
        column_names=["ts", "user_id", "event", "value"],
        settings={"async_insert": 1},
    )
    return {"accepted": True}


@app.get("/stats/daily")
def stats_daily(limit: int = 30):
    rows = app.state.ch.query(
        """
        SELECT day, sum(cnt) AS total_events, round(sum(sum_value), 2) AS total_value
        FROM events_daily
        GROUP BY day
        ORDER BY day DESC
        LIMIT %(limit)s
        """,
        parameters={"limit": limit},
    ).result_rows
    return [
        {"day": str(day), "events": int(events), "total_value": float(value)}
        for day, events, value in rows
    ]
