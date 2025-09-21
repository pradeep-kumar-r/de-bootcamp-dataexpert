import sys
import os

# Add the 'src' directory to the Python path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from datetime import date, datetime
from pyspark.sql import SparkSession
from tests.test_manager import TestManager
from jobs.host_activity_reduced import job_logic

def main():
    spark = SparkSession.builder.appName('host_activity_reduced_test').getOrCreate()
    test_manager = TestManager(test_name='host_activity_reduced_test', spark_sess=spark)

    # Mock Input Data for the 'test_events_denorm' table
    test_events_denorm = [
        {'device_id': 1, 'user_id': 1, 'referrer': 'ref1', 'host': 'host1', 'url': 'url1', 'event_time': datetime(2023, 1, 1, 12, 0, 0), 'event_date': date(2023, 1, 1), 'browser_type': 'chrome', 'os_type': 'windows', 'device_type': 'pc'},
        {'device_id': 2, 'user_id': 2, 'referrer': 'ref2', 'host': 'host1', 'url': 'url2', 'event_time': datetime(2023, 1, 1, 12, 1, 0), 'event_date': date(2023, 1, 1), 'browser_type': 'chrome', 'os_type': 'windows', 'device_type': 'pc'},
        {'device_id': 3, 'user_id': 3, 'referrer': 'ref3', 'host': 'host2', 'url': 'url3', 'event_time': datetime(2023, 1, 1, 12, 2, 0), 'event_date': date(2023, 1, 1), 'browser_type': 'firefox', 'os_type': 'mac', 'device_type': 'pc'},
        {'device_id': 4, 'user_id': 1, 'referrer': 'ref1', 'host': 'host1', 'url': 'url1', 'event_time': datetime(2023, 1, 2, 12, 0, 0), 'event_date': date(2023, 1, 2), 'browser_type': 'chrome', 'os_type': 'windows', 'device_type': 'pc'},
        {'device_id': 5, 'user_id': 1, 'referrer': 'ref1', 'host': 'host1', 'url': 'url1', 'event_time': datetime(2023, 1, 2, 12, 1, 0), 'event_date': date(2023, 1, 2), 'browser_type': 'chrome', 'os_type': 'windows', 'device_type': 'pc'},
        {'device_id': 6, 'user_id': 3, 'referrer': 'ref3', 'host': 'host2', 'url': 'url3', 'event_time': datetime(2023, 1, 3, 12, 0, 0), 'event_date': date(2023, 1, 3), 'browser_type': 'firefox', 'os_type': 'mac', 'device_type': 'pc'},
        {'device_id': 7, 'user_id': 1, 'referrer': 'ref1', 'host': 'host1', 'url': 'url1', 'event_time': datetime(2023, 2, 1, 12, 0, 0), 'event_date': date(2023, 2, 1), 'browser_type': 'chrome', 'os_type': 'windows', 'device_type': 'pc'}
    ]
    test_manager.create_table_from_data(test_events_denorm, 'test_events_denorm')

    # Expected output for the 'test_host_activity_reduced' table
    expected_output = [
        {'mth': date(2023, 1, 1), 'host': 'host1', 'hit_array': [2, 2], 'unique_visitors': [2, 1]},
        {'mth': date(2023, 1, 1), 'host': 'host2', 'hit_array': [1, 1], 'unique_visitors': [1, 1]},
        {'mth': date(2023, 2, 1), 'host': 'host1', 'hit_array': [1], 'unique_visitors': [1]}
    ]

    job_logic(spark, 
              source_table_name=test_manager.source_table_name, 
              target_table_name="test_host_activity_reduced")
    
    test_manager.set_target_table("test_host_activity_reduced")
    test_manager.assert_table_equals(expected_output)
    
if __name__ == '__main__':
    main()
    