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