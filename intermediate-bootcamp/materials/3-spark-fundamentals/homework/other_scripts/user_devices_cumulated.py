from datetime import timedelta
from pyspark.sql import SparkSession
import pyspark.sql.functions as F


def main() -> None:
    spark = SparkSession.builder.appName('Jupyter').getOrCreate()
    spark.conf.set("spark.sql.sources.partitionOverwriteMode", "dynamic")

        # This is the query we will be will be rewriting in spark sql

        # - A DDL for an `user_devices_cumulated` table that has:
        #   - a `device_activity_datelist` which tracks a users active days by `browser_type`
        #   - data type here should look similar to `MAP<STRING, ARRAY[DATE]>`
        #     - or you could have `browser_type` as a column with multiple rows for each user

    # - A cumulative query to generate `device_activity_datelist` from `events`

    spark.sql("DROP TABLE IF EXISTS bootcamp.user_devices_cumulated")

    spark.sql("""
        CREATE TABLE IF NOT EXISTS bootcamp.user_devices_cumulated (
            user_id VARCHAR(20),
            browser_type VARCHAR(20),
            device_activity_datelist ARRAY<DATE>,
            as_of_date DATE
        )
        USING ICEBERG
        PARTITIONED BY (as_of_date)
    """)

    min_date = spark.table("bootcamp.events_denorm").select(F.min(F.col("event_date"))).first()[0]
    max_date = spark.table("bootcamp.events_denorm").select(F.max(F.col("event_date"))).first()[0]
    current_date = min_date
    while current_date <= max_date:
        print(f"Processing date: {current_date}")
        yesterday_dt = current_date - timedelta(days=1)
        query = f"""
            MERGE INTO bootcamp.user_devices_cumulated t
            USING (
                WITH today_events AS (
                    SELECT DISTINCT user_id, browser_type, event_date
                    FROM bootcamp.events_denorm
                    WHERE event_date = TO_DATE('{current_date}')
                ),
                yesterday_cumulated AS (
                    SELECT *
                    FROM bootcamp.user_devices_cumulated
                    WHERE as_of_date = TO_DATE('{yesterday_dt}')
                )
                SELECT
                    COALESCE(y.user_id, t.user_id) AS user_id,
                    COALESCE(y.browser_type, t.browser_type) AS browser_type,
                    CASE
                        WHEN y.device_activity_datelist IS NULL THEN ARRAY(t.event_date)
                        WHEN t.event_date IS NOT NULL THEN concat(y.device_activity_datelist, ARRAY(t.event_date))
                        ELSE y.device_activity_datelist
                    END AS device_activity_datelist,
                    TO_DATE('{current_date}') AS as_of_date
                FROM yesterday_cumulated y
                FULL OUTER JOIN today_events t 
                    ON y.user_id = t.user_id AND y.browser_type = t.browser_type
            ) s
            ON t.user_id = s.user_id AND t.browser_type = s.browser_type AND t.as_of_date = s.as_of_date
            WHEN MATCHED THEN
                UPDATE SET
                    device_activity_datelist = s.device_activity_datelist
            WHEN NOT MATCHED THEN
                INSERT (user_id, browser_type, device_activity_datelist, as_of_date)
                VALUES (s.user_id, s.browser_type, s.device_activity_datelist, s.as_of_date)
        """
        spark.sql(query)
        current_date += timedelta(days=1)
    spark.stop()
    

if __name__ == '__main__':
    main()
    