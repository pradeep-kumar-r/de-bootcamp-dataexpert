-- *** HOMEWORK ***
-- - A monthly, reduced fact table DDL `host_activity_reduced`
--    - month
--    - host
--    - hit_array - think COUNT(1)
--    - unique_visitors array -  think COUNT(DISTINCT user_id)

-- - An incremental query that loads `host_activity_reduced`
--   - day-by-day


DROP TABLE IF EXISTS host_activity_reduced;

CREATE TABLE host_activity_reduced (
    "month" DATE,
    host TEXT,
    hit_array INT[],
    unique_visitors INT[],
    PRIMARY KEY (month, host)
);

DO $$
    DECLARE
        min_date DATE;
        max_date DATE;
        dt DATE;
    BEGIN
        SELECT MIN(event_date)::DATE, MAX(event_date)::DATE INTO min_date, max_date FROM events_dedup_denorm;

        dt := min_date;
        
        WHILE dt <= max_date LOOP

            INSERT INTO host_activity_reduced
            WITH
            history AS (
                SELECT
                "month",
                host,
                hit_array,
                unique_visitors
                FROM host_activity_reduced
                WHERE "month" < DATE_TRUNC('month', dt)::DATE
            ),
            current_month AS (
                SELECT
                "month",
                host,
                hit_array,
                unique_visitors
                FROM host_activity_reduced
                WHERE "month" = DATE_TRUNC('month', dt)::DATE
            ),
            today AS (
                SELECT DISTINCT
                DATE_TRUNC('month', event_date) AS "month",
                host,
                COUNT(1) AS daily_hits,
                COUNT(DISTINCT user_id) AS daily_unique_visitors
                FROM events_dedup_denorm
                WHERE event_date = dt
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
            ) appended_data
            ON CONFLICT ("month", host)
            DO UPDATE SET 
                hit_array = EXCLUDED.hit_array,
                unique_visitors = EXCLUDED.unique_visitors;

        dt := dt + INTERVAL '1 day';
        END LOOP;

    COMMIT;
END $$;