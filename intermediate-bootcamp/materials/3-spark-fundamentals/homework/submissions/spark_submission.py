import re
from pyspark.sql import SparkSession
import pyspark.sql.functions as F

# (Query 1) Initialize session, disable auto broadcast join, enable bucketing
spark = SparkSession.builder.appName('Jupyter').enableHiveSupport().getOrCreate()
spark.conf.set("spark.sql.autoBroadcastJoinThreshold", "-1")
spark.conf.set("spark.sql.bucketing.enabled", "true")

# Specify configs/constants
data_dir: str = '/home/iceberg/data'

# DDL
spark.sql("CREATE DATABASE IF NOT EXISTS bootcamp;")
    
# Load csv files into dataframes
matches_df = spark.read \
    .option("header", "true") \
    .option("inferSchema", "true") \
    .csv(f"{data_dir}/matches.csv") \
    .withColumnRenamed("mapid", "map_id")

match_details_df = spark.read \
    .option("header", "true") \
    .option("inferSchema", "true") \
    .csv(f"{data_dir}/match_details.csv")

medals_matches_players_df = spark.read \
    .option("header", "true") \
    .option("inferSchema", "true") \
    .csv(f"{data_dir}/medals_matches_players.csv")

medals_df = spark.read \
    .option("header", "true") \
    .option("inferSchema", "true") \
    .csv(f"{data_dir}/medals.csv") \
    .withColumnRenamed("classification", "medal_classification") \
    .withColumnRenamed("description", "medal_description") \
    .withColumnRenamed("name", "medal_name") \
    .withColumnRenamed("count", "medal_count") \
    .withColumnRenamed("difficulty", "medal_difficulty")

maps_df = spark.read \
    .option("header", "true") \
    .option("inferSchema", "true") \
    .csv(f"{data_dir}/maps.csv") \
    .withColumnRenamed("mapid", "map_id") \
    .withColumnRenamed("name", "map_name") \
    .withColumnRenamed("description", "map_description")
    

# Query 2: Broadcasting maps & medals tables

maps_broadcast = F.broadcast(maps_df)
medals_broadcast = F.broadcast(medals_df)

# Query 3: Bucketing matches, match_details & medals_matches_players

matches_df.write.mode("overwrite").bucketBy(16, "match_id").sortBy("match_id").saveAsTable("bootcamp.matches_bucketed")
match_details_df.write.mode("overwrite").bucketBy(16, "match_id").sortBy("match_id").saveAsTable("bootcamp.match_details_bucketed")
medals_matches_players_df.write.mode("overwrite").bucketBy(16, "match_id").sortBy("match_id").saveAsTable("bootcamp.medals_matches_players_bucketed")

matches_bucketed = spark.table("bootcamp.matches_bucketed")
match_details_bucketed = spark.table("bootcamp.match_details_bucketed")
medals_matches_players_bucketed = spark.table("bootcamp.medals_matches_players_bucketed")

# Joining all datasets to get the final denormalized dataset for analytics

bucked_joined_temp = medals_matches_players_bucketed.join(
        matches_bucketed,
        on="match_id",
        how="inner"
    ).join(
        match_details_bucketed, 
        on=["match_id","player_gamertag"], 
        how="inner"
    )

# Verify the join plan
print("Join plan for bucketed joins:")
bucked_joined_temp.explain("formatted")

final_joined_data = bucked_joined_temp.join(
        medals_broadcast,
        on="medal_id",
        how="left"
    ).join(
        maps_broadcast,
        on="map_id",
        how="left"
    )

final_joined_data.write.mode("overwrite").format("parquet").saveAsTable("bootcamp.final_joined_data")
final_joined_data.cache()


# Query 4: Transforming & analyzing the final denormalized dataset to answer the following questions

# 4a - Which player averages the most kills per game?
kills = final_joined_data.dropDuplicates(["match_id", "player_gamertag"]) \
    .groupBy("player_gamertag") \
    .agg(
        F.sum("player_total_kills").alias("kills"),
        F.count("match_id").alias("games"),
        F.avg("player_total_kills").alias("kills_per_game"),
    ) \
    .orderBy(F.desc("kills_per_game"))

print(kills.first())

# 4b - Which playlist gets played the most?

playlists = final_joined_data.groupBy("playlist_id", "playlist_name") \
    .agg(
        F.countDistinct("match_id").alias("matches_played")
    ) \
    .orderBy(F.desc("matches_played"))

print(playlists.first())

# 4c - Which map gets played the most?

maps = final_joined_data.groupBy("map_id", "map_name") \
    .agg(
        F.countDistinct("match_id").alias("matches_played")
    ) \
    .orderBy(F.desc("matches_played"))

print(maps.first())

# 4d - Which map do players get the most Killing Spree medals on?

medals_analytics = final_joined_data.groupBy("map_name", "medal_name") \
    .agg(
        F.sum("medal_count")
    ) \
    .filter(F.col("medal_name") == "Killing Spree") \
    .orderBy(F.desc("medal_count"))
    
print(medals_analytics.first())


final_joined_data.unpersist()

# Query 5: Experimenting with "sortWithinPartitions" to optimize dataset size

def measure_partition_sizes(spark_sess, table_name, exp_name):
    try:
        # df = spark_sess.table(f"bootcamp.{table_name}")
        # size_bytes = df.rdd.map(lambda x: len(str(x))).sum()
        size_bytes = spark.sql(f"SELECT SUM(file_size_in_bytes) as size FROM bootcamp.{table_name}.files").first().size
        size_mb = size_bytes / (1024*1024)
        return {
            'experiment': exp_name,
            "size_mb": size_mb,
            "status": "SUCCESS"
        }
    except:
        return {
            'experiment': exp_name,
            "size_mb": float('inf'),
            "status": "FAILED"
        }

def sort_and_write(df, partition_col: str, table_name: str):
    df.repartition(partition_col) \
    .write.mode("overwrite") \
    .partitionBy(partition_col) \
    .sortWithinPartitions(["map_id", "playlist_id", "medal_id"]) \
    .format("parquet") \
    .saveAsTable(f"bootcamp.{table_name}")


experiment_results = []

# Unsorted data
final_joined_data = spark.table("bootcamp.final_joined_data")
experiment_results.append(measure_partition_sizes(spark, "final_joined_data", "Unsorted"))

# Data sorted by playlist_id
sort_and_write(final_joined_data, "playlist_id", "sorted_playlist_id")
experiment_results.append(measure_partition_sizes(spark, "sorted_playlist_id", "Sorted - playlists"))

# Data sorted by map_id
sort_and_write(final_joined_data, "map_id", "sorted_map_id")
experiment_results.append(measure_partition_sizes(spark, "sorted_map_id", "Sorted - map"))

# Data sorted by medal_id
sort_and_write(final_joined_data, "medal_id", "sorted_medal_id")
experiment_results.append(measure_partition_sizes(spark, "sorted_medal_id", "Sorted - medal"))

print("Experiment Results:\n\n")
print(experiment_results)
print("The best experiment is:\n\n")
best_experiment = sorted(experiment_results, key = lambda x: x['size_mb'])[0]
print(best_experiment)



spark.stop()