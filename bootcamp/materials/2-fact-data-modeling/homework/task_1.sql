
-- *** HOMEWORK ***
    -- - A query to deduplicate `game_details` from Day 1 so there's no duplicates

CREATE TABLE game_details_dedup AS
SELECT DISTINCT
game_id,
team_id,
team_abbreviation,
team_city,
player_id,
player_name,
nickname,
start_position,
comment,
min,
fgm,
fga,
fg_pct,
fg3m,
fg3a,
fg3_pct,
ftm,
fta,
ft_pct,
oreb,
dreb,
reb,
ast,
stl,
blk,
"TO",
pf,
pts,
plus_minus
FROM game_details
GROUP BY game_id,
team_id,
player_id;