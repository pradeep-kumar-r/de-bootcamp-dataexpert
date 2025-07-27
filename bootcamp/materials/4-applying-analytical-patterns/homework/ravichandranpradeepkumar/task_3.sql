-- HOMEWORK

--   - What is the most games a team has won in a 90 game stretch? 
WITH
game_winners AS (
    SELECT DISTINCT
    game_id,
    game_date_est,
    COALESCE(season, -1) as season,
    home_team_id as team_id,
    CASE WHEN home_team_wins = 1 THEN 'WIN' ELSE 'LOSS' END as result
    FROM games
    
    UNION ALL
    
    SELECT DISTINCT
    game_id,
    game_date_est,
    COALESCE(season, -1) as season,
    visitor_team_id as team_id,
    CASE WHEN home_team_wins = 1 THEN 'LOSS' ELSE 'WIN' END as result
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
),
rolling_wins AS (
    SELECT DISTINCT
    td.team_name,
    MIN(gw.game_date_est) OVER(
        PARTITION BY gw.team_id
        ORDER BY gw.game_date_est
        ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
        ) as window_start_date,
    gw.game_date_est as window_end_date,
    COUNT(gw.game_id) OVER(
        PARTITION BY gw.team_id
        ORDER BY gw.game_date_est
        ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
        ) as num_games_90rw,
    SUM(CASE WHEN gw.result = 'WIN' THEN 1 ELSE 0 END) OVER(
        PARTITION BY gw.team_id
        ORDER BY gw.game_date_est
        ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
        ) as num_wins_90rw
    FROM game_winners gw
    LEFT JOIN team_dim td on gw.team_id = td.team_id
)
SELECT *
FROM rolling_wins
ORDER BY num_wins_90rw DESC
LIMIT 1;


--   - How many games in a row did LeBron James score over 10 points a game?
WITH
player_points_sequence AS (
    SELECT DISTINCT
    gd.game_id,
    gd.player_id,
    gd.player_name,
    gd.pts,
    g.game_date_est,
    SUM(CASE WHEN gd.pts <= 10 THEN 1 ELSE 0 END) 
            OVER (PARTITION BY gd.player_id ORDER BY g.game_date_est) AS streak_group
    FROM game_details gd
    LEFT JOIN games g on gd.game_id = g.game_id
),
streak AS (
    SELECT
    player_id,
    player_name,
    streak_group,
    COUNT(*) as streak_length,
    MIN(game_date_est) as streak_start_date,
    MAX(game_date_est) as streak_end_date
    FROM player_points_sequence
    WHERE pts > 10
    GROUP BY player_id, player_name, streak_group
)
SELECT
player_name,
streak_length,
streak_start_date,
streak_end_date
FROM streak
ORDER BY streak_length DESC
LIMIT 1;