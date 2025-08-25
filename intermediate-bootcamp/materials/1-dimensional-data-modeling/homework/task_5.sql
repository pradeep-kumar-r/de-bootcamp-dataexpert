-- *** HOMEWORK ***
-- Incremental query for `actors_history_scd`: 
-- Write an "incremental" query that combines the previous year's SCD data with new incoming data from the `actors` table.

-- 'actors_history_scd'
-- actorid,
-- actor,
-- quality_class,
-- is_active,
-- start_year,
-- end_year


CREATE TEMP TABLE actors_history_scd_temp AS
WITH
history_records AS (
    SELECT *
    FROM actors_history_scd
    WHERE end_year < 2020
),
current_year_data AS (
    SELECT *
    FROM actors
    WHERE current_year = 2021
),
last_year_records AS (
    SELECT *
    FROM actors_history_scd
    WHERE end_year = 2020
),
new_actor_records AS (
    SELECT cyd.actorid,
    cyd.actor,
    cyd.quality_class,
    cyd.is_active,
    cyd.current_year as start_year,
    cyd.current_year as end_year
    FROM current_year_data cyd
    LEFT JOIN last_year_records lyr ON cyd.actorid = lyr.actorid
    WHERE lyr.actorid IS NULL
),
last_year_records_unchanged AS (
    SELECT lyr.actorid,
    lyr.actor,
    lyr.quality_class,
    lyr.is_active,
    lyr.start_year,
    lyr.end_year+1 as end_year
    FROM last_year_records lyr
    LEFT JOIN current_year_data cyd ON lyr.actorid = cyd.actorid
    WHERE cyd.actorid IS NULL

    UNION ALL
    
    SELECT lyr.actorid,
    lyr.actor,
    lyr.quality_class,
    lyr.is_active,
    lyr.start_year,
    lyr.end_year+1 as end_year
    FROM last_year_records lyr
    INNER JOIN current_year_data cyd ON lyr.actorid = cyd.actorid
    WHERE cyd.quality_class = lyr.quality_class AND cyd.is_active = lyr.is_active
),
last_year_records_changed AS (
    SELECT lyr.actorid,
    lyr.actor,
    cyd.quality_class,
    cyd.is_active,
    cyd.current_year as start_year,
    cyd.current_year as end_year
    FROM last_year_records lyr
    INNER JOIN current_year_data cyd ON lyr.actorid = cyd.actorid
    WHERE cyd.quality_class <> lyr.quality_class OR cyd.is_active <> lyr.is_active
    
    UNION ALL

    SELECT lyr.actorid,
    lyr.actor,
    lyr.quality_class,
    lyr.is_active,
    lyr.start_year,
    lyr.end_year
    FROM last_year_records lyr
    INNER JOIN current_year_data cyd ON lyr.actorid = cyd.actorid
    WHERE cyd.quality_class <> lyr.quality_class OR cyd.is_active <> lyr.is_active
)
SELECT * FROM history_records
UNION ALL
SELECT * FROM last_year_records_unchanged
UNION ALL
SELECT * FROM last_year_records_changed
UNION ALL
SELECT * FROM new_actor_records;


-- Committing in one transaction to preserve atomicity
BEGIN;
    TRUNCATE actors_history_scd;
    INSERT INTO actors_history_scd 
    SELECT * 
    FROM actors_history_scd_temp;
COMMIT;

DROP TABLE actors_history_scd_temp;