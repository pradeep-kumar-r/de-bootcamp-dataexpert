from pyspark.sql import SparkSession


def job_logic(spark: SparkSession, 
              source_table_name: str = "actors",
              target_table_name: str = "actors_history_scd") -> None:
    
    spark.sql(f"DROP TABLE IF EXISTS bootcamp.{target_table_name}")
    
    spark.sql(f"""
        CREATE TABLE IF NOT EXISTS bootcamp.{target_table_name} (
            actorid STRING,
            actor STRING,
            quality_class STRING,
            is_active BOOLEAN,
            start_year INT,
            end_year INT
        )
        USING ICEBERG
        PARTITIONED BY (start_year)
    """)
    
    rows = spark.table(f'bootcamp.{source_table_name}').count()
    print(f"Source Table: {source_table_name}, Rows: {rows}")
    
    actors_streak_aggregated = spark.sql(f"""
        WITH 
        actors_change AS (
            SELECT
            actorid,
            actor,
            current_year,
            LAG(current_year, 1) OVER (PARTITION BY actorid ORDER BY current_year) as prev_year,
            quality_class,
            is_active,
            COALESCE(quality_class, '') <> LAG(COALESCE(quality_class, ''), 1) OVER (PARTITION BY actorid ORDER BY current_year) OR
            COALESCE(is_active, false) <> LAG(COALESCE(is_active, false), 1) OVER (PARTITION BY actorid ORDER BY current_year) OR
            LAG(quality_class, 1) OVER (PARTITION BY actorid ORDER BY current_year) IS NULL
            as change
            FROM bootcamp.{source_table_name}
            WHERE current_year <= 2020
        ),
        actors_streak AS (
            SELECT
            actorid,
            actor,
            current_year,
            quality_class,
            is_active,
            SUM(CASE WHEN change THEN 1 ELSE 0 END) OVER (PARTITION BY actorid ORDER BY current_year) as streak
            FROM actors_change
        )
        SELECT
        actorid,
        actor,
        streak,
        quality_class,
        is_active,
        CAST(min(current_year) AS INT) as start_year,
        CAST(max(current_year) AS INT) as end_year
        FROM actors_streak
        GROUP BY actorid, actor, streak, quality_class, is_active
    """)
    
    actors_streak_aggregated.createOrReplaceTempView("actors_streak_aggregated")
    
    rows = spark.table('actors_streak_aggregated').count()
    print(f"Intermediate Table: actors_streak_aggregated, Rows: {rows}")
    
    spark.sql(f"""
        INSERT INTO bootcamp.{target_table_name}
        SELECT actorid,
        actor,
        quality_class,
        is_active,
        start_year,
        end_year
        FROM actors_streak_aggregated
    """)

    rows = spark.table(f'bootcamp.{target_table_name}').count()
    print(f"Target Table: {target_table_name}, Rows: {rows}")
    

def main() -> None:
    spark = SparkSession.builder.appName('actors_history_scd').getOrCreate()
    spark.conf.set("spark.sql.sources.partitionOverwriteMode", "dynamic")
    job_logic(spark, source_table_name="actors", target_table_name="actors_history_scd")
    spark.stop()
    
if __name__ == '__main__':
    main()
    