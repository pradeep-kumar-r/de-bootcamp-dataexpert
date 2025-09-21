from datetime import timedelta
from pyspark.sql import SparkSession
import pyspark.sql.functions as F


def job_logic(spark: SparkSession, 
              source_table_name: str = "events_denorm",
              target_table_name: str = "host_activity_reduced") -> None:
    
    # This is the query we will be will be rewriting in spark sql

    # -- *** HOMEWORK ***
    # -- - A monthly, reduced fact table DDL `host_activity_reduced`
    # --    - month
    # --    - host
    # --    - hit_array - think COUNT(1)
    # --    - unique_visitors array -  think COUNT(DISTINCT user_id)

    # -- - An incremental query that loads `host_activity_reduced`
    # --   - day-by-day

    spark.sql(f"DROP TABLE IF EXISTS bootcamp.{target_table_name}")

    spark.sql(f"""
        CREATE TABLE IF NOT EXISTS bootcamp.{target_table_name} (
            mth DATE,
            host VARCHAR(20),
            hit_array ARRAY<INT>,
            unique_visitors ARRAY<INT>
        )
        USING ICEBERG
        PARTITIONED BY (mth)
    """)

    min_date = spark.table(f"bootcamp.{source_table_name}").select(F.min(F.col("event_date"))).first()[0]
    max_date = spark.table(f"bootcamp.{source_table_name}").select(F.max(F.col("event_date"))).first()[0]
    current_date = min_date

    while current_date <= max_date:
        print(f"Processing date: {current_date}")
        query = f"""
            MERGE INTO bootcamp.{target_table_name} t
            USING (
                WITH history AS (
                    SELECT
                    mth,
                    host,
                    hit_array,
                    unique_visitors
                    FROM bootcamp.{target_table_name}
                    WHERE mth < CAST(DATE_TRUNC('MONTH', DATE('{current_date}')) AS DATE)
                ),
                current_month AS (
                    SELECT
                        host,
                        hit_array,
                        unique_visitors
                    FROM bootcamp.{target_table_name}
                    WHERE mth = CAST(DATE_TRUNC('MONTH', DATE('{current_date}')) AS DATE)
                ),
                today AS (
                    SELECT
                        host,
                        CAST(COUNT(1) AS BIGINT) AS daily_hits,
                        COUNT(DISTINCT user_id) AS daily_unique_visitors
                    FROM bootcamp.{source_table_name}
                    WHERE event_date = DATE('{current_date}')
                    GROUP BY host
                )
                SELECT *
                FROM (
                    SELECT mth, host, hit_array, unique_visitors
                    FROM history
                    UNION ALL
                    SELECT
                        CAST(DATE_TRUNC('MONTH', DATE('{current_date}')) AS DATE) AS mth,
                        COALESCE(t.host, cm.host) AS host,
                        CASE
                            WHEN cm.hit_array IS NULL THEN ARRAY(t.daily_hits)
                            WHEN t.daily_hits IS NOT NULL THEN concat(cm.hit_array, ARRAY(t.daily_hits))
                            ELSE cm.hit_array
                        END AS hit_array,
                        CASE
                            WHEN cm.unique_visitors IS NULL THEN ARRAY(t.daily_unique_visitors)
                            WHEN t.daily_unique_visitors IS NOT NULL THEN concat(cm.unique_visitors, ARRAY(t.daily_unique_visitors))
                            ELSE cm.unique_visitors
                        END AS unique_visitors
                    FROM today t
                    FULL OUTER JOIN current_month cm ON t.host = cm.host
                ) u
            ) s
            ON t.host = s.host AND t.mth = s.mth
            WHEN MATCHED THEN
                UPDATE SET
                    hit_array = s.hit_array,
                    unique_visitors = s.unique_visitors
            WHEN NOT MATCHED THEN
                INSERT (mth, host, hit_array, unique_visitors)
                VALUES (s.mth, s.host, s.hit_array, s.unique_visitors)
        """        
        spark.sql(query)
        current_date += timedelta(days=1)
    
def main() -> None:
    spark = SparkSession.builder.appName('Jupyter').getOrCreate()
    spark.conf.set("spark.sql.sources.partitionOverwriteMode", "dynamic")
    job_logic(spark)
    spark.stop()

if __name__ == '__main__':
    main()
    