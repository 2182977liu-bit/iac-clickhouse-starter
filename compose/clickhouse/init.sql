-- 首次启动（数据目录为空）时自动执行；改了本文件后需要 make clean 再 make up 才会重新执行

CREATE DATABASE IF NOT EXISTS app;

-- 原始事件表
CREATE TABLE IF NOT EXISTS app.events (
    ts      DateTime,
    user_id UInt64,
    event   String,
    value   Float64
)
ENGINE = MergeTree
PARTITION BY toYYYYMM(ts)
ORDER BY (user_id, ts);

-- 按天预聚合结果表
CREATE TABLE IF NOT EXISTS app.events_daily (
    day       Date,
    user_id   UInt64,
    cnt       UInt64,
    sum_value Float64
)
ENGINE = SummingMergeTree
ORDER BY (day, user_id);

-- 物化视图：只处理“创建之后”写入 events 的数据
CREATE MATERIALIZED VIEW IF NOT EXISTS app.mv_events_daily
TO app.events_daily AS
SELECT
    toDate(ts) AS day,
    user_id,
    count()    AS cnt,
    sum(value) AS sum_value
FROM app.events
GROUP BY day, user_id;
