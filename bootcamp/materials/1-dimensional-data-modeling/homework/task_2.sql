-- Check min & max of 'year' in the dataset
SELECT min(year), max(year) from actor_films; -- min is 1970, max is 2021


-- *** HOMEWORK ***
-- Cumulative table generation query: Write a query that populates the `actors` table one year at a time.


-- 1. Create an intermediate table at a actor x year level aggregating all films
CREATE TABLE actors_intermediate AS
WITH actor_films_transformed AS (
    SELECT 
    actor,
    actorid,
    year,
    votes,
    rating,
    film,
    filmid,
    ROW(film,votes,rating,filmid)::film_struct as film_details
    FROM actor_films
)
SELECT DISTINCT
actor,
actorid,
year,
SUM(votes * rating)/SUM(votes) as wgt_avg_rating,
ARRAY_AGG(film_details) AS films
FROM actor_films_transformed
GROUP BY actor, actorid, year;


-- 2. Cumulative table filling - use a loop to automate filling data one year at a time
-- This is a massive speed up since there are 52 years of data there

DO $$
DECLARE
    y int;
    start_year int;
    end_year int;

BEGIN
    SELECT MIN(year), MAX(year) INTO start_year, end_year FROM actors_intermediate;

    FOR y IN start_year..end_year LOOP
        INSERT INTO actors
        WITH 
        history AS (
            SELECT * FROM actors WHERE current_year = y-1
        ),
        current AS (
            SELECT * FROM actors_intermediate WHERE year = y
        )
        SELECT
        COALESCE(h.actorid, cy.actorid) as actorid,
        COALESCE(h.actor, cy.actor) as actor,
        COALESCE(cy.year, h.current_year+1) as current_year,
        CASE
            WHEN h.films IS NULL THEN cy.films
            WHEN cy.films IS NOT NULL THEN h.films || cy.films
            ELSE h.films
        END as films,
        COALESCE(CASE
                WHEN cy.wgt_avg_rating > 8.0 THEN 'star'
                WHEN cy.wgt_avg_rating > 7.0 THEN 'good'
                WHEN cy.wgt_avg_rating > 6.0 THEN 'average'
                ELSE 'bad'
            END::quality_enum, 
        h.quality_class) as quality_class,
        CASE
            WHEN cy.films IS NOT NULL THEN TRUE
            ELSE FALSE
        END as is_active
        FROM history h
        FULL OUTER JOIN current cy ON h.actorid = cy.actorid;
    END LOOP;
END $$;


-- 3. An ALTERNATE way to populate the actors table is to create a loop and insert records one year at a time
-- Creating a list of years between 1970 and 2021 first, then cross joining with actors_intermediate data
-- to get all eligible actor x year combinations (from their first year till 2021)
-- Then join with actors_intermediate to get all data for rows (actor x years) when the actor was active
-- Then use an aggregation query (that has subqueries referencing itself to get the final cumulative table filled)

INSERT INTO actors
WITH 
years AS (
    SELECT generate_series(1970, 2021) as year
),
actor_start_year AS (
    SELECT actorid, actor, MIN(year) as start_year
    FROM actors_intermediate
    GROUP BY actorid, actor
),
actor_eligible_years AS (
    SELECT asy.actorid, asy.actor, y.year
    FROM actor_start_year asy
    CROSS JOIN years y 
    WHERE asy.start_year <= y.year
),
actor_all_years_data AS (
    SELECT 
    aey.actorid, 
    aey.actor,
    aey.year as current_year, 
    ai.films,
    ai.wgt_avg_rating,
    CASE 
        WHEN ai.wgt_avg_rating > 8.0 THEN 'star'
        WHEN ai.wgt_avg_rating > 7.0 THEN 'good'
        WHEN ai.wgt_avg_rating > 6.0 THEN 'average'
        ELSE 'bad'
    END::quality_enum as quality_class,
    CASE WHEN ai.films IS NOT NULL THEN TRUE ELSE FALSE END as is_active
    FROM actor_eligible_years aey
    LEFT JOIN actors_intermediate ai on ai.year = aey.year and ai.actorid = aey.actorid
),
cumulative_data AS (
    SELECT
    actorid,
    actor,
    current_year,
    ARRAY(
        SELECT UNNEST(films)
        FROM actor_all_years_data aayd_sub
        WHERE aayd_sub.actorid = aayd.actorid
        AND aayd_sub.current_year <= aayd.current_year
        ORDER BY aayd_sub.current_year
    ) as films,
    CASE 
        WHEN quality_class IS NOT NULL THEN quality_class
        ELSE (
            SELECT LAST_VALUE(quality_class) OVER(PARTITION BY actorid ORDER BY current_year DESC)
            FROM actor_all_years_data aayd_sub
            WHERE aayd_sub.actorid = aayd.actorid
            AND aayd_sub.current_year <= aayd.current_year
        )
    END as quality_class,
    COALESCE(is_active, FALSE) as is_active
    FROM actor_all_years_data aayd
)
SELECT * FROM cumulative_data;
