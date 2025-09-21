from pyspark.sql import SparkSession
import pyspark.sql.functions as F
from pyspark.sql.types import (
    StructType, StructField, StringType, TimestampType, LongType, DoubleType
)


def main() -> None:
    spark = SparkSession.builder.appName('EventsDenorm').getOrCreate()
    spark.conf.set("spark.sql.sources.partitionOverwriteMode", "dynamic")
    data_dir: str = '/home/iceberg/data'
    
    events_df = spark.read \
        .option("inferSchema", "true") \
        .option("header", "true") \
        .csv(f"{data_dir}/events.csv") \
        .withColumn("event_date", F.to_date(F.col("event_time")))

    devices_df = spark.read \
        .option("inferSchema", "true") \
        .option("header", "true") \
        .csv(f"{data_dir}/devices.csv")

    events_denorm = events_df.join(
        devices_df, on="device_id", how="left"
    )

    events_denorm.write \
        .format("iceberg") \
        .mode("overwrite") \
        .partitionBy("event_date") \
        .saveAsTable("bootcamp.events_denorm")

    spark.stop()


if __name__ == '__main__':
    main()
