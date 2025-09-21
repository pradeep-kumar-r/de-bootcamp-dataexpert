import os
import shutil
from typing import List, Dict, Any
from pyspark.sql import SparkSession

class TestManager:
    def __init__(self, test_name: str, spark_sess: SparkSession):
        self.test_name = test_name
        self.spark_sess = spark_sess
        self.source_table_name = None
        self.target_table_name = None
        
    def create_table_from_data(self, data: List[Dict[str, Any]], table_name: str):
        df = self.spark_sess.createDataFrame(data)
        df.write.mode("overwrite").format("iceberg").saveAsTable(f"bootcamp.{table_name}")
        self.source_table_name = table_name
        
    def run_job(self, job_main_function):
        job_main_function()
        # Handled externally without using this wrapper

    def set_target_table(self, table_name: str):
        self.target_table_name = table_name

    def assert_table_equals(self, expected_data: List[Dict[str, Any]]):
        actual_df = self.spark_sess.table(f"bootcamp.{self.target_table_name}")
        
        if not expected_data:
            assert actual_df.count() == 0, "Test Failed: Actual table is not empty when expected is."
            print(f"PASS: Both expected and actual for '{self.target_table_name}' are empty.")
            return

        col_order = list(expected_data[0].keys())
        expected_df = self.spark_sess.createDataFrame(expected_data).select(col_order)

        try:
            assert actual_df.count() == expected_df.count(), \
                f"FAIL: Row count mismatch in '{self.target_table_name}'. Expected {expected_df.count()}, got {actual_df.count()}"
            
            actual_sorted = actual_df.select(col_order).orderBy(col_order)
            expected_sorted = expected_df.orderBy(col_order)

            diff = actual_sorted.exceptAll(expected_sorted)
            if diff.count() != 0:
                print(f"FAIL: Data mismatch in table '{self.target_table_name}'. Difference:")
                diff.show()
                assert False, "Data mismatch found."

            print(f"PASS: Table '{self.target_table_name}' matches expected data.")

        except Exception as e:
            print(f"An error occurred during assertion for table '{self.target_table_name}'.")
            print("Expected Data:")
            expected_df.show()
            print("Actual Data:")
            actual_df.show()
            raise e