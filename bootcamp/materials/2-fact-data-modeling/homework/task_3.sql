-- *** HOMEWORK ***
-- - A cumulative query to generate `device_activity_datelist` from `events`
-- - A `datelist_int` generation query. Convert the `device_activity_datelist` column into a `datelist_int` column 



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
SELECT DISTINCT
e.user_id::TEXT,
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
FROM (SELECT DISTINCT * FROM events) e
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
) d ON e.device_id = d.device_id
WHERE e.user_id IS NOT NULL;
    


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
                browser_type,
                device_activity_datelist,
                as_of_date
                FROM user_devices_cumulated
                WHERE as_of_date = dt - INTERVAL '1 day'
            ),
            today AS (
                SELECT DISTINCT
                user_id,
                browser_type,
                event_date::TEXT
                FROM events_dedup_denorm
                WHERE event_date = dt AND user_id IS NOT NULL
            )
            SELECT DISTINCT
            COALESCE(h.user_id, t.user_id) as user_id,
            COALESCE(h.browser_type, t.browser_type) as browser_type,
            CASE
                WHEN h.device_activity_datelist IS NULL THEN ARRAY[t.event_date::TEXT]
                WHEN t.event_date IS NOT NULL THEN h.device_activity_datelist || ARRAY[t.event_date::TEXT]
                ELSE h.device_activity_datelist
            END as device_activity_datelist,
            COALESCE(DATE(t.event_date), h.as_of_date + INTERVAL '1 day')::DATE as as_of_date
            FROM history h
            FULL OUTER JOIN today t ON h.user_id = t.user_id;
        
        dt := dt + INTERVAL '1 day';
        END LOOP;
    COMMIT;
END $$;


-- - Creating `datelist_int` column
SELECT *,
CARDINALITY(device_activity_datelist)::BIT(32) AS datelist_int
FROM user_devices_cumulated;

