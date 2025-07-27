-- HOMEWORK

-- - A query that uses `GROUPING SETS` to do efficient aggregations of `game_details` data
--   - Aggregate this dataset along the following dimensions
--     - player and team
--       - Answer questions like who scored the most points playing for one team?
--     - player and season
--       - Answer questions like who scored the most points in one season?
--     - team
--       - Answer questions like which team has won the most games?

DROP TABLE IF EXISTS master_agg;

CREATE TABLE master_agg AS
WITH
game_player_fact AS (
    SELECT 
    COALESCE(game_id, -1) as game_id,
    COALESCE(team_id, -1) as team_id,
    COALESCE(player_id, -1) as player_id,
    COALESCE(player_name, nickname, 'N/A') as player_name,
    COALESCE(pts, 0) as pts
    FROM game_details
),
game_dim AS (
    SELECT DISTINCT
    game_id,
    COALESCE(season, -1) as season,
    CASE WHEN home_team_wins = 1 THEN home_team_id ELSE visitor_team_id END as winning_team_id,
    CASE WHEN home_team_wins = 1 THEN visitor_team_id ELSE home_team_id END as losing_team_id
    FROM games
),
team_dim AS (
    SELECT DISTINCT
    COALESCE(team_id, -1) as team_id,
    CASE 
        WHEN nickname IS NOT NULL THEN TRIM(city || ' ' || nickname)
        ELSE 'N/A'
    END as team_name
    FROM teams
)
SELECT
gpf.player_id,
gpf.player_name,
gpf.team_id,
td.team_name,
gpf.game_id,
gd.season,
SUM(gpf.pts) as total_points,
SUM(CASE WHEN gpf.team_id = gd.winning_team_id THEN 1 ELSE 0 END) as total_wins,
SUM(CASE WHEN gpf.team_id = gd.losing_team_id THEN 1 ELSE 0 END) as total_losses
FROM game_player_fact gpf
LEFT JOIN game_dim gd ON gpf.game_id = gd.game_id
LEFT JOIN team_dim td on gpf.team_id = td.team_id
GROUP BY GROUPING SETS (
    (gpf.player_id, gpf.player_name, gpf.team_id, td.team_name),
    (gpf.player_id, gpf.player_name, gd.season),
    (td.team_name, gpf.game_id)
);


-- - Answer questions like who scored the most points playing for one team?
SELECT player_name, team_name, total_points
FROM master_agg
WHERE 1=1
AND season IS NULL
AND player_name IS NOT NULL
AND team_name IS NOT NULL
AND game_id IS NULL
ORDER BY total_points DESC
LIMIT 1;

-- - Answer questions like who scored the most points in one season?
SELECT player_name, season, total_points
FROM master_agg
WHERE 1=1
AND season IS NOT NULL
AND player_name IS NOT NULL
AND team_name IS NULL
AND game_id IS NULL
ORDER BY total_points DESC
LIMIT 1;


--  - Answer questions like which team has won the most games?
SELECT DISTINCT team_name, SUM(win) OVER (PARTITION BY team_name) as total_wins
FROM (
    SELECT team_name, game_id, MAX(CASE WHEN total_wins > 0 THEN 1 ELSE 0 END) as win
    FROM master_agg
    WHERE 1=1
    AND season IS NULL
    AND player_name IS NULL
    AND team_name IS NOT NULL
    AND game_id IS NOT NULL
    GROUP BY team_name, game_id
) agg
ORDER BY total_wins DESC
LIMIT 1;
 
-- - A query that uses window functions on `game_details` to find out the following things:
--   - What is the most games a team has won in a 90 game stretch? 
--   - How many games in a row did LeBron James score over 10 points a game?
