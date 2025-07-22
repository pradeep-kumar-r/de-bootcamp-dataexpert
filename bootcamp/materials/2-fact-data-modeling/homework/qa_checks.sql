-- Check duplicates in events
SELECT COUNT(*),
    COUNT(
        DISTINCT(
            user_id,
            device_id,
            event_time,
            host,
            referrer,
            url
        )
    )
FROM events;
SELECT user_id,
    device_id,
    event_time,
    host,
    referrer,
    url,
    COUNT(*) as cnt
FROM events
GROUP BY 1,
    2,
    3,
    4,
    5,
    6
HAVING COUNT(*) > 1
ORDER BY cnt DESC;
WITH history AS (
    SELECT user_id,
        device_activity_datelist,
        as_of_date
    FROM user_devices_cumulated
    WHERE as_of_date = DATE('2023-01-01') - INTERVAL '1 day'
),
today AS (
    SELECT user_id,
        event_date,
        JSONB_OBJECT_AGG(browser_type, ARRAY [event_date::TEXT]) as browser_date_json
    FROM events_dedup_denorm
    WHERE event_date = DATE('2023-01-01')
    GROUP BY 1,
        2
),
merged_data AS (
    SELECT COALESCE(h.user_id, t.user_id) as user_id,
        COALESCE(t.event_date, h.as_of_date + INTERVAL '1 day')::DATE as as_of_date,
        h.device_activity_datelist,
        t.browser_date_json
    FROM history h
        FULL OUTER JOIN today t ON h.user_id = t.user_id
),
unnested_merged_json AS (
    SELECT user_id,
        as_of_date,
        key,
        value
    FROM merged_data
        CROSS JOIN LATERAL JSONB_EACH(device_activity_datelist)
    UNION ALL
    SELECT user_id,
        as_of_date,
        key,
        value
    FROM merged_data
        CROSS JOIN LATERAL JSONB_EACH(browser_date_json)
),
unnested_arrays AS (
    SELECT user_id,
        as_of_date,
        key,
        jsonb_array_elements(value) as element
    FROM unnested_merged_json
    WHERE jsonb_typeof(value) = 'array'
    UNION ALL
    SELECT user_id,
        as_of_date,
        key,
        value as element
    FROM unnested_merged_json
    WHERE jsonb_typeof(value) != 'array'
),
stacked_json AS (
    SELECT user_id,
        as_of_date,
        key,
        jsonb_agg(DISTINCT element) AS merged_value
    FROM unnested_arrays
    GROUP BY user_id,
        as_of_date,
        key
),
data_dump AS (
    SELECT user_id,
        as_of_date,
        jsonb_object_agg(key, merged_value) AS merged_json
    FROM stacked_json
    GROUP BY user_id,
        as_of_date
)
SELECT user_id,
    as_of_date,
    COUNT(*)
FROM data_dump
GROUP BY 1,
    2
HAVING COUNT(*) > 1;
-- JSONB_OBJECT_AGG(
--         CASE
--             WHEN h.device_activity_datelist IS NULL THEN t.browser_date_json
--             WHEN h.device_activity_datelist ? t.browser_type THEN
--                 h.device_activity_datelist || t.browser_date_json
--             ELSE h.device_activity_datelist || JSONB_BUILD_OBJECT(t.browser_type, t.date_array)::jsonb
--         END
--      ) as device_activity_datelist,
SELECT MIN(event_date)::DATE,
    MAX(event_date)::DATE
FROM events_dedup_denorm;


-- { "Other": ["2023-01-03"],
-- "Chrome": ["2023-01-03", "2023-01-11", "2023-01-31"],
-- "Android": ["2023-01-11", "2023-01-31"],
-- "Unknown": ["2023-01-11"] }

SELECT user_id,
device_activity_datelist,
as_of_date
FROM user_devices_cumulated
WHERE as_of_date = DATE('2023-01-03') - INTERVAL '1 day'




WITH
history AS (
    SELECT user_id,
    browser_type,
    device_activity_datelist,
    as_of_date
    FROM user_devices_cumulated
    WHERE as_of_date = DATE('2023-01-01') - INTERVAL '1 day'
),
today AS (
    SELECT DISTINCT
    user_id,
    browser_type,
    event_date,
    ARRAY[event_date::DATE] as datelist
    FROM events_dedup_denorm
    WHERE event_date = DATE('2023-01-01')
),
datadump AS (
SELECT 
COALESCE(h.user_id, t.user_id) as user_id,
COALESCE(h.browser_type, t.browser_type) as browser_type,
CASE
    WHEN h.device_activity_datelist IS NULL THEN t.datelist
    WHEN t.datelist IS NOT NULL THEN h.device_activity_datelist || t.datelist
    ELSE h.device_activity_datelist
END as device_activity_datelist,
COALESCE(t.event_date, h.as_of_date + INTERVAL '1 day')::DATE as as_of_date
FROM history h
FULL OUTER JOIN today t ON h.user_id = t.user_id
)
SELECT user_id, browser_type, as_of_date, COUNT(*)
FROM datadump
GROUP BY 1,2,3
HAVING COUNT(*)>1;



WITH
history AS (
    SELECT
    "month",
    host,
    hit_array,
    unique_visitors
    FROM host_activity_reduced
    WHERE "month" < DATE_TRUNC('month', DATE('2023-01-01'))::DATE
),
current_month AS (
    SELECT
    "month",
    host,
    hit_array,
    unique_visitors
    FROM host_activity_reduced
    WHERE "month" = DATE_TRUNC('month', DATE('2023-01-01'))::DATE
),
today AS (
    SELECT DISTINCT
    DATE_TRUNC('month', event_date)::DATE AS "month",
    host,
    COUNT(1) AS daily_hits,
    COUNT(DISTINCT user_id) AS daily_unique_visitors
    FROM events_dedup_denorm
    WHERE event_date = DATE('2023-01-01')
    GROUP BY 1,2
)
SELECT *
FROM (
    SELECT * FROM history
    
    UNION ALL
    
    SELECT 
    COALESCE(t."month", cm."month") as "month",
    COALESCE(t.host, cm.host) as host,
    CASE 
        WHEN cm.hit_array IS NULL then ARRAY[t.daily_hits]
        WHEN t.daily_hits IS NOT NULL then cm.hit_array || ARRAY[t.daily_hits]
        ELSE cm.hit_array
    END as hit_array,
    CASE 
        WHEN cm.unique_visitors IS NULL then ARRAY[t.daily_unique_visitors]
        WHEN t.daily_unique_visitors IS NOT NULL then cm.unique_visitors || ARRAY[t.daily_unique_visitors]
        ELSE cm.unique_visitors
    END as unique_visitors
    FROM current_month cm
    FULL OUTER JOIN today t ON cm.host = t.host and cm."month" = t."month"
) appended_data;