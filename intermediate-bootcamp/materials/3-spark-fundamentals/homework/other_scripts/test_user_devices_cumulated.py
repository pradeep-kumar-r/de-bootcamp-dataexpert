import sys
sys.path.append('src')

from datetime import date
import pyspark.sql.functions as F
from tests.test_manager import TestManager


def monthly_host_activity_transform(events_df, existing_activity_df, processing_date):
    today_df = (
        events_df
        .filter(F.col("event_date") == processing_date)
        .groupBy("host")
        .agg(
            F.sum(F.lit(1)).alias("daily_hits"),
            F.countDistinct("user_id").alias("daily_unique_visitors")
        )
    )

    output_df = (
        existing_activity_df
        .unionByName(today_df, allowMissingColumns=True)
        .groupBy("host")
        .agg(
            F.collect_list(F.coalesce(F.col("daily_hits"))).alias("hit_array"),
            F.collect_list(F.coalesce(F.col("daily_unique_visitors"))).alias("unique_visitors")
        )
    )
    return output_df


if __name__ == '__main__':
    test_manager = TestManager(app_name='TestHostActivityReduced')

    # Fake Inputs
    events_data = [
        ('host1', 'user1', date(2023, 1, 1)),
        ('host1', 'user2', date(2023, 1, 1)),
        ('host2', 'user3', date(2023, 1, 1)),
        ('host1', 'user1', date(2023, 1, 2)),
    ]
    events_schema = ["host", "user_id", "event_date"]
    events_df = test_manager.create_df(events_data, events_schema)

    existing_activity_data = [
        ('host1', [2], [2]),
    ]
    existing_activity_schema = ["host", "hit_array", "unique_visitors"]
    existing_activity_df = test_manager.create_df(existing_activity_data, existing_activity_schema)

    expected_data = [
        ('host1', [2, 1], [2, 1]), 
        ('host2', [1], [1]),
    ]
    expected_schema = ["host", "hit_array", "unique_visitors"]
    expected_df = test_manager.create_df(expected_data, expected_schema)

    processing_date = date(2023, 1, 2)
    actual_df = monthly_host_activity_transform(events_df, existing_activity_df, processing_date)

    actual_df = actual_df.withColumn("hit_array", F.sort_array("hit_array")) \
                         .withColumn("unique_visitors", F.sort_array("unique_visitors"))
    expected_df = expected_df.withColumn("hit_array", F.sort_array("hit_array")) \
                           .withColumn("unique_visitors", F.sort_array("unique_visitors"))

    test_manager.compare_dfs(actual_df, expected_df)

    test_manager.stop()