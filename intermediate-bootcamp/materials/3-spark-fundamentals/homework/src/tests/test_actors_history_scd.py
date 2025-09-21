import sys
import os

# Add the 'src' directory to the Python path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from pyspark.sql import SparkSession
from tests.test_manager import TestManager
from jobs.actors_history_scd import job_logic

def main():
    spark = SparkSession.builder.appName('actors_history_scd_test').getOrCreate()
    test_manager = TestManager(test_name='actors_history_scd_test', spark_sess=spark)

    # Mock Input Data for the 'actors' table
    test_actors_data = [
        {'actorid': 'nm0000138', 'actor': 'Leonardo DiCaprio', 'quality_class': 'Star', 'is_active': True, 'current_year': 1998},
        {'actorid': 'nm0000138', 'actor': 'Leonardo DiCaprio', 'quality_class': 'Star', 'is_active': True, 'current_year': 1999},
        {'actorid': 'nm0000138', 'actor': 'Leonardo DiCaprio', 'quality_class': 'Star', 'is_active': False, 'current_year': 2000},
        
        {'actorid': 'nm0000154', 'actor': 'Tom Hanks', 'quality_class': 'Good', 'is_active': True, 'current_year': 1998},
        {'actorid': 'nm0000154', 'actor': 'Tom Hanks', 'quality_class': 'Star', 'is_active': True, 'current_year': 1999},
        {'actorid': 'nm0000154', 'actor': 'Tom Hanks', 'quality_class': 'Average', 'is_active': True, 'current_year': 2000},

        {'actorid': 'nm0000243', 'actor': 'Brad Pitt', 'quality_class': 'Average', 'is_active': True, 'current_year': 1998},
        {'actorid': 'nm0000243', 'actor': 'Brad Pitt', 'quality_class': 'Average', 'is_active': False, 'current_year': 1999},
        {'actorid': 'nm0000243', 'actor': 'Brad Pitt', 'quality_class': 'Average', 'is_active': False, 'current_year': 2000},
    ]
    test_manager.create_table_from_data(test_actors_data, 'test_actors')

    # Expected output for the 'actors_history_scd' table
    expected_output = [
        {'actorid': 'nm0000138', 'actor': 'Leonardo DiCaprio', 'quality_class': 'Star', 'is_active': True, 'start_year': 1998, 'end_year': 1999},
        {'actorid': 'nm0000138', 'actor': 'Leonardo DiCaprio', 'quality_class': 'Star', 'is_active': False, 'start_year': 2000, 'end_year': 2000},
        {'actorid': 'nm0000154', 'actor': 'Tom Hanks', 'quality_class': 'Good', 'is_active': True, 'start_year': 1998, 'end_year': 1998},
        {'actorid': 'nm0000154', 'actor': 'Tom Hanks', 'quality_class': 'Star', 'is_active': True, 'start_year': 1999, 'end_year': 1999},
        {'actorid': 'nm0000154', 'actor': 'Tom Hanks', 'quality_class': 'Average', 'is_active': True, 'start_year': 2000, 'end_year': 2000},
        {'actorid': 'nm0000243', 'actor': 'Brad Pitt', 'quality_class': 'Average', 'is_active': True, 'start_year': 1998, 'end_year': 1998},
        {'actorid': 'nm0000243', 'actor': 'Brad Pitt', 'quality_class': 'Average', 'is_active': False, 'start_year': 1999, 'end_year': 2000}
    ]

    job_logic(spark, 
              source_table_name=test_manager.source_table_name, 
              target_table_name="test_actors_history_scd")
    
    test_manager.set_target_table("test_actors_history_scd")
    test_manager.assert_table_equals(expected_output)
    
if __name__ == '__main__':
    main()
    