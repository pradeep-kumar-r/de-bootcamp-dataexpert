-- *** HOMEWORK ***
-- Backfill query for `actors_history_scd`: Write a "backfill" query that can populate the entire `actors_history_scd` table in a single query.


INSERT INTO actors_history_scd
WITH 
actors_change AS (
    SELECT
    actorid,
    actor,
    current_year,
    LAG(current_year, 1) OVER (PARTITION BY actorid ORDER BY current_year) as prev_year,
    quality_class,
    is_active,
    quality_class <> LAG(quality_class, 1) OVER (PARTITION BY actorid ORDER BY current_year) OR 
    is_active <> LAG(is_active, 1) OVER (PARTITION BY actorid ORDER BY current_year) OR
    LAG(is_active, 1) OVER (PARTITION BY actorid ORDER BY current_year) IS NULL
    as change
    FROM actors
    WHERE current_year <= 2020 -- backfill everything assuming current year is 2020. makes space for the next task to write incremental query for 2021 data
),
actors_streak AS (
    SELECT
    actorid,
    actor,
    current_year,
    quality_class,
    is_active,
    SUM(CASE WHEN change THEN 1 ELSE 0 END) OVER (PARTITION BY actorid ORDER BY current_year 
                    -- ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
                    ) as streak
    FROM actors_change
),
actors_streak_aggregated AS (
    SELECT
    actorid,
    actor,
    streak,
    quality_class,
    is_active,
    min(current_year) as start_year,
    max(current_year) as end_year
    FROM actors_streak
    GROUP BY actorid, actor, streak, quality_class, is_active
)
SELECT actorid,
actor,
quality_class,
is_active,
start_year,
end_year
FROM actors_streak_aggregated;
