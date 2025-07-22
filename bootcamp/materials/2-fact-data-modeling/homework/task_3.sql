-- *** HOMEWORK ***
-- - A cumulative query to generate `device_activity_datelist` from `events`


-- Create a de-duped & denormalized version of events while joining device info
DROP TABLE IF EXISTS events_dedup_denorm;

CREATE TABLE events_dedup_denorm (
    user_id TEXT,
    device_id TEXT,
    event_time TIMESTAMP,
    event_date DATE,
    device_type TEXT,
    device_version TEXT,
    browser_type TEXT,
    browser_version TEXT,
    os_type TEXT,
    os_version TEXT,
    host TEXT,
    referrer TEXT,
    url TEXT,
    PRIMARY KEY (user_id, event_time)
);

INSERT INTO events_dedup_denorm
SELECT e.user_id::TEXT,
e.device_id::TEXT,
e.event_time::TIMESTAMP,
DATE_TRUNC('day', e.event_time::TIMESTAMP)::DATE AS event_date,
COALESCE(d.device_type, 'Unknown') AS device_type,
COALESCE(d.device_version, 'Unknown') AS device_version,
COALESCE(d.browser_type, 'Unknown') AS browser_type,
COALESCE(d.browser_version, 'Unknown') AS browser_version,
COALESCE(d.os_type, 'Unknown') AS os_type,
COALESCE(d.os_version, 'Unknown') AS os_version,
e.host,
e.referrer,
e.url
FROM (
    SELECT DISTINCT * 
    FROM events 
    WHERE user_id IS NOT NULL
) e
LEFT JOIN (
    SELECT DISTINCT
    device_id,
    device_type,
    device_version_major::TEXT || '.' || device_version_minor::TEXT || '.' || device_version_patch::TEXT as device_version,
    browser_type,
    browser_version_major::TEXT || '.' || browser_version_minor::TEXT || '.' || browser_version_patch::TEXT as browser_version,
    os_type,
    os_version_major::TEXT || '.' || os_version_minor::TEXT || '.' || os_version_patch::TEXT as os_version
    FROM devices 
) d ON e.device_id = d.device_id;
    

-- Append data to user_devices_cumulated, one day at a time
DO $$
    DECLARE
        min_date DATE;
        max_date DATE;
        dt DATE;

    BEGIN
        SELECT MIN(event_date)::DATE, MAX(event_date)::DATE INTO min_date, max_date
        FROM events_dedup_denorm;

        dt := min_date;

        WHILE dt <= max_date LOOP
            INSERT INTO user_devices_cumulated
            WITH
            history AS (
                SELECT user_id,
                device_activity_datelist,
                as_of_date
                FROM user_devices_cumulated
                WHERE as_of_date = dt - INTERVAL '1 day'
            ),
            today AS (
                SELECT user_id,
                event_date,
                JSONB_OBJECT_AGG(browser_type, ARRAY[event_date::TEXT]) as browser_date_json
                FROM events_dedup_denorm
                WHERE event_date = dt
                GROUP BY 1,2
            ),
            merged_data AS (
                SELECT 
                COALESCE(h.user_id, t.user_id) as user_id,
                COALESCE(t.event_date, h.as_of_date + INTERVAL '1 day')::DATE as as_of_date,
                h.device_activity_datelist,
                t.browser_date_json
                FROM history h
                FULL OUTER JOIN today t ON h.user_id = t.user_id
            ),
            unnested_merged_json AS (
                SELECT
                user_id,
                as_of_date,
                key,
                value
                FROM merged_data
                CROSS JOIN LATERAL JSONB_EACH(device_activity_datelist)
                UNION ALL
                SELECT
                user_id,
                as_of_date,
                key,
                value
                FROM merged_data
                CROSS JOIN LATERAL JSONB_EACH(browser_date_json)
            ),
            unnested_arrays AS (
                SELECT
                    user_id,
                    as_of_date,
                    key,
                    jsonb_array_elements(value) as element
                FROM unnested_merged_json
                WHERE jsonb_typeof(value) = 'array'
                
                UNION ALL
                
                SELECT
                    user_id,
                    as_of_date,
                    key,
                    value as element
                FROM unnested_merged_json
                WHERE jsonb_typeof(value) != 'array'
            ),
            stacked_json AS (
                SELECT
                    user_id,
                    as_of_date,
                    key,
                    jsonb_agg(DISTINCT element) AS merged_value
                FROM unnested_arrays
                GROUP BY user_id, as_of_date, key
            )
            SELECT
            user_id,
            jsonb_object_agg(key, merged_value) AS device_activity_datelist,
            as_of_date
            FROM stacked_json
            GROUP BY user_id, as_of_date
            ON CONFLICT (user_id, as_of_date) DO UPDATE
            SET device_activity_datelist = EXCLUDED.device_activity_datelist;
        
        dt := dt + INTERVAL '1 day';

        END LOOP;
    COMMIT;
END $$;
