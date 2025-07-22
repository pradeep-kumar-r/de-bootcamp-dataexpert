
-- *** HOMEWORK ***
    -- - A query to deduplicate `game_details` from Day 1 so there's no duplicates

CREATE TABLE game_details_dedup AS
SELECT DISTINCT * FROM game_details;