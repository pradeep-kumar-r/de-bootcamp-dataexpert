-- *** HOMEWORK ***
-- - A DDL for `hosts_cumulated` table 
--   - a `host_activity_datelist` which logs to see which dates each host is experiencing any activity


-- Create a de-duped & denormalized version of events while joining device info
DROP TABLE IF EXISTS hosts_dedup;

CREATE TABLE hosts_dedup (
    user_id TEXT,
    device_id TEXT,
    event_time TIMESTAMP,
    event_date DATE,
    host TEXT,
    referrer TEXT,
    url TEXT,
    PRIMARY KEY (host, event_time)
);

INSERT INTO hosts_dedup
SELECT DISTINCT
user_id::TEXT,
device_id::TEXT,
event_time::TIMESTAMP,
DATE_TRUNC('day', event_time::TIMESTAMP)::DATE AS event_date,
host,
referrer,
url
FROM events 
WHERE host IS NOT NULL;
    

DROP TABLE IF EXISTS hosts_cumulated;

CREATE TABLE hosts_cumulated (
    host TEXT,
    host_activity_datelist DATE[],
    as_of_date DATE,
    PRIMARY KEY (host, as_of_date)
);

-- Append data to user_devices_cumulated, one day at a time
DO $$
    DECLARE
        min_date DATE;
        max_date DATE;
        dt DATE;

    BEGIN
        SELECT MIN(event_date)::DATE, MAX(event_date)::DATE INTO min_date, max_date
        FROM hosts_dedup;

        dt := min_date;

        WHILE dt <= max_date LOOP
            INSERT INTO hosts_cumulated
            WITH
            history AS (
                SELECT host,
                host_activity_datelist,
                as_of_date
                FROM hosts_cumulated
                WHERE as_of_date = dt - INTERVAL '1 day'
            ),
            today AS (
                SELECT DISTINCT host,
                event_date::DATE
                FROM hosts_dedup
                WHERE event_date = dt
            )
            SELECT 
            COALESCE(h.host, t.host) as host,
            CASE
                WHEN h.host_activity_datelist IS NULL THEN ARRAY[t.event_date::DATE]
                WHEN t.event_date IS NOT NULL THEN 
                    h.host_activity_datelist || ARRAY[t.event_date::DATE]
                ELSE h.host_activity_datelist
            END as host_activity_datelist,
            COALESCE(t.event_date::DATE, h.as_of_date + INTERVAL '1 day') as as_of_date
            FROM history h
            FULL OUTER JOIN today t ON h.host = t.host
            ON CONFLICT (host, as_of_date) DO UPDATE
            SET host_activity_datelist = EXCLUDED.host_activity_datelist;
        
        dt := dt + INTERVAL '1 day';

        END LOOP;
    COMMIT;
END $$;
