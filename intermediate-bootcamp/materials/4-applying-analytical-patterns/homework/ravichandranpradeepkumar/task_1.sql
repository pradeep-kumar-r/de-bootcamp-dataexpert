-- HOMEWORK

-- The homework this week will be using the `players`, `players_scd`, and `player_seasons` tables from week 1
-- - A query that does state change tracking for `players`
--   - A player entering the league should be `New`
--   - A player leaving the league should be `Retired`
--   - A player staying in the league should be `Continued Playing`
--   - A player that comes out of retirement should be `Returned from Retirement`
--   - A player that stays out of the league should be `Stayed Retired`
  

DROP TABLE IF EXISTS players_state_change;

CREATE TABLE players_state_change (
  player_name TEXT,
  state_change TEXT,
  first_season INTEGER,
  last_season INTEGER,
  current_season INTEGER,
  PRIMARY KEY (player_name, current_season)
);


DO $$
  DECLARE seas INTEGER;
  DECLARE min_season INTEGER;
  DECLARE max_season INTEGER;
  BEGIN
    SELECT MIN(season), MAX(season) INTO min_season, max_season FROM player_seasons;
    FOR seas IN min_season..max_season LOOP
      INSERT INTO players_state_change
      WITH
      history AS (
        SELECT *
        FROM players_state_change
        WHERE current_season = seas - 1
      ),
      current AS (
        SELECT *
        FROM player_seasons
        WHERE season = seas
      )
      SELECT
      COALESCE(h.player_name, c.player_name) AS player_name,
      CASE 
        WHEN c.season IS NOT NULL THEN
          CASE
            WHEN h.current_season is NULL THEN 'New'
            WHEN h.last_season = h.current_season THEN 'Continued Playing'
            ELSE 'Returned from Retirement'
          END
        ELSE
          CASE
            WHEN h.current_season = h.last_season THEN 'Retired'
            ELSE 'Stayed Retired'
          END
      END AS state_change,
      COALESCE(h.first_season, c.season) AS first_season,
      COALESCE(c.season, h.last_season) AS last_season,
      COALESCE(c.season, h.current_season+1) AS current_season
      FROM history h
      FULL OUTER JOIN current c ON h.player_name = c.player_name;
    END LOOP;
  COMMIT;
END $$;
