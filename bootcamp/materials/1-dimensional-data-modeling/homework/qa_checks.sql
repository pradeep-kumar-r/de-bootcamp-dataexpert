
-- 2. Cumulative Table

SELECT
COUNT(DISTINCT actorid) as actors,
COUNT(DISTINCT year) as years,
COUNT(DISTINCT(actorid, year)) as actor_year_combos,
COUNT(*) as rows,
SUM(CASE WHEN actorid IS NULL THEN 1 END) as null_actorid,
SUM(CASE WHEN year IS NULL THEN 1 END) as null_year,
SUM(CASE WHEN quality_class IS NULL THEN 1 END) as null_quality_class,
SUM(CASE WHEN is_active IS NULL THEN 1 END) as null_is_active
FROM actors;

SELECT 
current_year, 
is_active, 
COUNT(DISTINCT actorid) as actors
FROM actors
GROUP BY current_year, is_active;


-- 4 & 5. SCD Table
-- Compare [[backfill from 2020 + 2021 incremental]] vs [[backfill from 2021]]


CREATE TEMP TABLE full_scd_backfill AS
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
FROM actors_streak_aggregated
ORDER BY actorid, start_year;


SELECT
COUNT(*) as n_rows,
COUNT(DISTINCT t1.actorid) as actors_t1,
COUNT(DISTINCT t2.actorid) as actors_t2,
COUNT(DISTINCT (t1.actorid, t1.start_year)) as actor_year_combos_t1,
COUNT(DISTINCT (t2.actorid, t2.start_year)) as actor_year_combos_t2,
COUNT(DISTINCT (t1.actorid, t1.quality_class, t1.is_active)) as actor_quality_class_is_active_combos_t1,
COUNT(DISTINCT (t2.actorid, t2.quality_class, t2.is_active)) as actor_quality_class_is_active_combos_t2,
SUM(CASE WHEN t1.actorid <> t2.actorid THEN 1 ELSE 0 END) as actorid_mismatch,
SUM(CASE WHEN t1.start_year <> t2.start_year THEN 1 ELSE 0 END) as start_year_mismatch,
SUM(CASE WHEN t1.quality_class <> t2.quality_class THEN 1 ELSE 0 END) as quality_class_mismatch,
SUM(CASE WHEN t1.is_active <> t2.is_active THEN 1 ELSE 0 END) as is_active_mismatch,
SUM(CASE WHEN t1.end_year <> t2.end_year THEN 1 ELSE 0 END) as end_year_mismatch,
SUM(CASE WHEN t1.quality_class <> t2.quality_class OR t1.is_active <> t2.is_active THEN 1 ELSE 0 END) as quality_class_or_is_active_mismatch,
SUM(CASE WHEN t1.actorid = t2.actorid AND (t1.quality_class <> t2.quality_class OR t1.is_active <> t2.is_active) THEN 1 ELSE 0 END) as actorid_and_quality_class_or_is_active_mismatch
FROM full_scd_backfill t1
FULL OUTER JOIN actors_history_scd t2
ON t1.actorid = t2.actorid and t1.start_year = t2.start_year


DROP TABLE IF EXISTS full_scd_backfill;

