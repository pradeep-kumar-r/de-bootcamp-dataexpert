-- *** HOMEWORK ***
-- - A DDL for `hosts_cumulated` table 
--   - a `host_activity_datelist` which logs to see which dates each host is experiencing any activity



-- Cumulative Table for hosts, load it one day at a time

DROP TABLE IF EXISTS hosts_cumulated;
CREATE TABLE hosts_cumulated (
    user_id TEXT,
    host TEXT,
    host_activity_datelist TEXT[],
    as_of_date DATE,
    PRIMARY KEY (user_id, host, as_of_date)
);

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
            INSERT INTO hosts_cumulated
            WITH
            history AS (
                SELECT 
                user_id,
                host,
                host_activity_datelist,
                as_of_date
                FROM hosts_cumulated
                WHERE as_of_date = dt - INTERVAL '1 day'
            ),
            today AS (
                SELECT DISTINCT
                user_id,
                host,
                event_date::TEXT
                FROM events_dedup_denorm
                WHERE event_date = dt
            )
            SELECT DISTINCT
            COALESCE(h.user_id, t.user_id) as user_id,
            COALESCE(h.host, t.host) as host,
            CASE
                WHEN h.host_activity_datelist IS NULL THEN ARRAY[t.event_date::TEXT]
                WHEN t.event_date IS NOT NULL THEN h.host_activity_datelist || ARRAY[t.event_date::TEXT]
                ELSE h.host_activity_datelist
            END as host_activity_datelist,
            COALESCE(DATE(t.event_date), h.as_of_date + INTERVAL '1 day')::DATE as as_of_date
            FROM history h
            FULL OUTER JOIN today t ON h.host = t.host;
        
        dt := dt + INTERVAL '1 day';
        END LOOP;
    COMMIT;
END $$;