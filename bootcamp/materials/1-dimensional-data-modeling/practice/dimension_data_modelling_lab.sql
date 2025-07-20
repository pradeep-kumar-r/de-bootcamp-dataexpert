SELECT * 
FROM player_seasons 
ORDER BY player_name 
LIMIT 10;


-- Create season stats as a struct field
DROP TYPE IF EXISTS season_stats;

CREATE TYPE season_stats AS (
    season INTEGER,
    age INTEGER,
    gp REAL,
    pts REAL,
    reb REAL,
    ast REAL
);

DROP TYPE IF EXISTS scoring_class;

CREATE TYPE scoring_class AS ENUM ('star', 'good', 'average', 'bad');


-- Create players table that has one row per player and summarizes all their season stats in an array of the season_stats struct field we created
DROP TABLE IF EXISTS players;

CREATE TABLE players (
    player_name TEXT NOT NULL,
    height TEXT,
    college TEXT,
    weight INTEGER,
    country TEXT,
    draft_year TEXT,
    draft_round TEXT,
    draft_number TEXT,
    season_stats season_stats[],
    years_since_last_season INTEGER,
    scoring_class scoring_class,
    is_active BOOLEAN,
    current_season INTEGER,
    PRIMARY KEY (player_name, current_season)
);


-- Check when the first & last seasons are
SELECT min(season), max(season) from player_seasons;
-- min = 1996
-- max = 2022


-- Insert data into players table by iteratively incrementing the "WHERE season = " part in 
-- both last_season & current_season CTEs
INSERT INTO players
WITH last_season AS (
    SELECT *
    FROM players
    WHERE current_season = 2022
),
current_season AS (
    SELECT *
    FROM player_seasons
    WHERE season = 2023
)
SELECT
COALESCE(ls.player_name, cs.player_name) as player_name,
COALESCE(ls.height, cs.height) as height,
COALESCE(ls.college, cs.college) as college,
COALESCE(ls.weight, cs.weight) as weight,
COALESCE(ls.country, cs.country) as country,
COALESCE(ls.draft_year, cs.draft_year) as draft_year,
COALESCE(ls.draft_round, cs.draft_round) as draft_round,
COALESCE(ls.draft_number, cs.draft_number) as draft_number,
CASE 
    WHEN ls.current_season IS NULL THEN 
    ARRAY[ROW(
        cs.season,
        cs.age,
        cs.gp,
        cs.pts,
        cs.reb,
        cs.ast
    )::season_stats]
    
    WHEN cs.season IS NOT NULL THEN 
    ls.season_stats || ARRAY[ROW(
        cs.season,
        cs.age,
        cs.gp,
        cs.pts,
        cs.reb,
        cs.ast
    )::season_stats]
    ELSE ls.season_stats
END as season_stats,
CASE
    WHEN cs.season IS NOT NULL THEN 0
    ELSE ls.years_since_last_season+1
END as years_since_last_season,
CASE 
    WHEN cs.season IS NOT NULL THEN
        CASE 
            WHEN cs.pts > 20 THEN 'star'
            WHEN cs.pts > 15 THEN 'good'
            WHEN cs.pts > 10 THEN 'average'
            ELSE 'bad'
        END::scoring_class
    ELSE ls.scoring_class 
END as scoring_class,
CASE
    WHEN cs.season IS NOT NULL THEN TRUE
    ELSE FALSE
END as is_active,
COALESCE(cs.season, ls.current_season+1) as current_season
FROM last_season ls
FULL OUTER JOIN current_season cs on ls.player_name = cs.player_name;


-- Check Michael Jordan's record as an example
SELECT *
FROM players
WHERE 1=1
AND player_name = 'Michael Jordan'
AND current_season = 2001
;

WITH jordan AS (
    SELECT player_name, 
    UNNEST(season_stats)::season_stats as stats
    FROM players
    WHERE 1=1
    AND player_name = 'Kobe Bryant' 
    AND current_season = 2015
)
SELECT *
-- player_name,
-- (stats::season_stats).*
FROM jordan;


-- Checking the most improved player between their first season & their peak season
WITH improvement AS (
    SELECT 
    player_name,
    current_season as last_season,
    ((season_stats[0])::season_stats).season as first_season,
    ((season_stats[0])::season_stats).pts as first_season_pts,
    ((season_stats[CARDINALITY(season_stats)])::season_stats).pts as last_season_pts
    FROM players
    WHERE ((season_stats[CARDINALITY(season_stats)])::season_stats).season = current_season
)
SELECT
player_name,
first_season,
last_season,
first_season_pts,
last_season_pts,
CASE
    WHEN first_season_pts is not NULL THEN last_season_pts/first_season_pts
    ELSE last_season_pts
END as improvement_factor
FROM improvement
ORDER BY improvement_factor DESC
LIMIT 10;


-- Create a seasons table to iteratively increment the "WHERE season = " part in 
-- both last_season & current_season CTEs
DROP TABLE IF EXISTS seasons;
CREATE TABLE seasons (
    season INTEGER PRIMARY KEY
);

INSERT INTO seasons
SELECT *
FROM generate_series(1996, 2022) as season;


-- Insert data into players table by iteratively incrementing the "WHERE season = " part in 
-- both last_season & current_season CTEs
INSERT INTO players
WITH last_season AS (
    SELECT *
    FROM players
    WHERE current_season = 2022
),
current_season AS (
    SELECT *
    FROM player_seasons
    WHERE season = 2023
)
SELECT
COALESCE(ls.player_name, cs.player_name) as player_name,
COALESCE(ls.height, cs.height) as height,
COALESCE(ls.college, cs.college) as college,
COALESCE(ls.weight, cs.weight) as weight,
COALESCE(ls.country, cs.country) as country,
COALESCE(ls.draft_year, cs.draft_year) as draft_year,
COALESCE(ls.draft_round, cs.draft_round) as draft_round,
COALESCE(ls.draft_number, cs.draft_number) as draft_number,
CASE 
    WHEN ls.current_season IS NULL THEN 
    ARRAY[ROW(
        cs.season,
        cs.age,
        cs.gp,
        cs.pts,
        cs.reb,
        cs.ast
    )::season_stats]
    
    WHEN cs.season IS NOT NULL THEN 
    ls.season_stats || ARRAY[ROW(
        cs.season,
        cs.age,
        cs.gp,
        cs.pts,
        cs.reb,
        cs.ast
    )::season_stats]
    ELSE ls.season_stats
END as season_stats,
CASE
    WHEN cs.season IS NOT NULL THEN 0
    ELSE ls.years_since_last_season+1
END as years_since_last_season,
CASE 
    WHEN cs.season IS NOT NULL THEN
        CASE 
            WHEN cs.pts > 20 THEN 'star'
            WHEN cs.pts > 15 THEN 'good'
            WHEN cs.pts > 10 THEN 'average'
            ELSE 'bad'
        END::scoring_class
    ELSE ls.scoring_class 
END as scoring_class,
CASE
    WHEN cs.season IS NOT NULL THEN TRUE
    ELSE FALSE
END as is_active,
COALESCE(cs.season, ls.current_season+1) as current_season
FROM last_season ls
FULL OUTER JOIN current_season cs on ls.player_name = cs.player_name and ls.current_season+1 = cs.season;