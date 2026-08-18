
-- 1. league standing displaying  games played, goals(for and against), points, wins, draw and losses
--- using Union All and  CTE to get home and away team points 
--- joining the CTE with team table to get the standard epl table

WITH team_performances AS (
    SELECT
        home_team_id AS team_id,
        CASE
            WHEN winner = 'HOME_TEAM' THEN 3
            WHEN winner = 'DRAW' THEN 1
            ELSE 0
        END AS points,
        home_score AS goals_for,
        away_score AS goals_against
    FROM matches

    UNION ALL

    SELECT
        away_team_id AS team_id,
        CASE
            WHEN winner = 'AWAY_TEAM' THEN 3
            WHEN winner = 'DRAW' THEN 1
            ELSE 0
        END AS points,
        away_score AS goals_for,
        home_score AS goals_against
    FROM matches
)
SELECT
    t.team_name,
    COUNT(*) AS matches_played,
    SUM(CASE WHEN tp.points = 3 THEN 1 ELSE 0 END) AS wins,
    SUM(CASE WHEN tp.points = 1 THEN 1 ELSE 0 END) AS draws,
    SUM(CASE WHEN tp.points = 0 THEN 1 ELSE 0 END) AS losses,
    SUM(tp.points) AS total_points,
    SUM(tp.goals_for) AS goals_for,
    SUM(tp.goals_against) AS goals_against,
    SUM(tp.goals_for) - SUM(tp.goals_against) AS goal_difference
FROM team_performances tp
JOIN teams t ON tp.team_id = t.team_id
GROUP BY t.team_name
ORDER BY total_points DESC, goal_difference DESC;




--- 2. percentage of home and aways teams wins also that of the draw game for the entire season 
SELECT
    winner,
    COUNT(*) AS matches,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS percentage
FROM matches
GROUP BY winner
ORDER BY matches DESC;


-- 3.Home vs away split: same idea as the standings query but seperated into home and away using "venue"label and union all

WITH team_venue_performance AS (
    SELECT
        home_team_id AS team_id,
        'HOME' AS venue,
        CASE
            WHEN winner = 'HOME_TEAM' THEN 3
            WHEN winner = 'DRAW' THEN 1
            ELSE 0
        END AS points,
        home_score AS goals_for,
        away_score AS goals_against
    FROM matches

    UNION ALL

    SELECT
        away_team_id AS team_id,
        'AWAY' AS venue,
        CASE
            WHEN winner = 'AWAY_TEAM' THEN 3
            WHEN winner = 'DRAW' THEN 1
            ELSE 0
        END AS points,
        away_score AS goals_for,
        home_score AS goals_against
    FROM matches
)
SELECT
    t.team_name,
    tvp.venue,
    COUNT(*) AS matches_played,
    SUM(tvp.points) AS total_points,
    SUM(tvp.goals_for) AS goals_for,
    SUM(tvp.goals_against) AS goals_against
FROM team_venue_performance tvp
JOIN teams t ON tvp.team_id = t.team_id
GROUP BY t.team_name, tvp.venue
ORDER BY t.team_name, tvp.venue;


--- 4.anlysing the team sttacking and defending strenght by the number of goals scored and concieved both homa and away games
WITH team_performances AS (
    SELECT
        home_team_id AS team_id,
        home_score AS goals_for,
        away_score AS goals_against
    FROM matches

    UNION ALL

    SELECT
        away_team_id AS team_id,
        away_score AS goals_for,
        home_score AS goals_against
    FROM matches
)
SELECT
    t.team_name,
    SUM(tp.goals_for) AS total_goals_for,
    SUM(tp.goals_against) AS total_goals_against
FROM team_performances tp
JOIN teams t ON tp.team_id = t.team_id
GROUP BY t.team_name
ORDER BY total_goals_for DESC;


--- 5.rolling 5 days match form for each team 
--- showing the win or loss and the match day
--- used windows functionand windows fram to get the rolling points 

WITH team_match_points AS (
    
    SELECT
        match_id,
        home_team_id AS team_id,
        matchday,
        match_date,
        CASE
            WHEN winner = 'HOME_TEAM' THEN 'W'
            WHEN winner = 'DRAW' THEN 'D'
            ELSE 'L'
        END AS result,
        CASE
            WHEN winner = 'HOME_TEAM' THEN 3
            WHEN winner = 'DRAW' THEN 1
            ELSE 0
        END AS points
    FROM matches

    UNION ALL

    
    SELECT
        match_id,
        away_team_id AS team_id,
        matchday,
        match_date,
        CASE
            WHEN winner = 'AWAY_TEAM' THEN 'W'
            WHEN winner = 'DRAW' THEN 'D'
            ELSE 'L'
        END AS result,
        CASE
            WHEN winner = 'AWAY_TEAM' THEN 3
            WHEN winner = 'DRAW' THEN 1
            ELSE 0
        END AS points
    FROM matches
)

SELECT
    t.team_name,
    tmp.matchday,
    tmp.match_date,
    tmp.result,
    tmp.points,

    SUM(tmp.points) OVER (
        PARTITION BY tmp.team_id
        ORDER BY tmp.match_date
        ROWS BETWEEN 4 PRECEDING AND CURRENT ROW
    ) AS rolling_5_match_points

FROM team_match_points tmp

JOIN teams t
    ON tmp.team_id = t.team_id

ORDER BY
    t.team_name,
    tmp.match_date;


--- 6. teams position after every match day 
--- points add up as match day goes on 


WITH team_match_points AS (

    SELECT
        match_id,
        home_team_id AS team_id,
        matchday,
        match_date,
        CASE
            WHEN winner = 'HOME_TEAM' THEN 3
            WHEN winner = 'DRAW' THEN 1
            ELSE 0
        END AS points
    FROM matches

    UNION ALL

    
    SELECT
        match_id,
        away_team_id AS team_id,
        matchday,
        match_date,
        CASE
            WHEN winner = 'AWAY_TEAM' THEN 3
            WHEN winner = 'DRAW' THEN 1
            ELSE 0
        END AS points
    FROM matches
),

team_standings AS (
    SELECT
        team_id,
        matchday,
        SUM(points) OVER (
            PARTITION BY team_id
            ORDER BY matchday
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS total_points
    FROM team_match_points
)

SELECT
    t.team_name,
    ts.matchday,
    ts.total_points,
    RANK() OVER (
        PARTITION BY ts.matchday
        ORDER BY ts.total_points DESC
    ) AS league_position
FROM team_standings ts
JOIN teams t
    ON ts.team_id = t.team_id
ORDER BY
    ts.matchday,
    league_position,
    t.team_name;


--- 7. comparing the league performance by home, away and draw during first halve and full time 

WITH match_results AS (
    SELECT
        match_id,

        CASE
            WHEN home_score_halftime > away_score_halftime THEN 'HOME_WIN'
            WHEN home_score_halftime < away_score_halftime THEN 'AWAY_WIN'
            ELSE 'DRAW'
        END AS half_time_result,

        CASE
            WHEN home_score > away_score THEN 'HOME_WIN'
            WHEN home_score < away_score THEN 'AWAY_WIN'
            ELSE 'DRAW'
        END AS full_time_result

    FROM matches
),

result_counts AS (
    SELECT
        half_time_result,
        full_time_result,
        COUNT(*) AS match_count
    FROM match_results
    GROUP BY
        half_time_result,
        full_time_result
)

SELECT
    half_time_result,
    full_time_result,
    match_count,

    ROUND(
        match_count * 100.0
        / SUM(match_count) OVER (),
        2
    ) AS percentage_of_matches

FROM result_counts

ORDER BY
    half_time_result,
    full_time_result;


--- 8. comback analysis for the season 

WITH match_results AS (
    SELECT
        match_id,

        CASE
            WHEN home_score_halftime > away_score_halftime THEN 'HOME_WINNING'
            WHEN home_score_halftime < away_score_halftime THEN 'AWAY_WINNING'
            ELSE 'DRAW'
        END AS half_time_result,

        CASE
            WHEN home_score > away_score THEN 'HOME_WIN'
            WHEN home_score < away_score THEN 'AWAY_WIN'
            ELSE 'DRAW'
        END AS full_time_result

    FROM matches
),

comebacks AS (
    SELECT
        match_id,
        half_time_result,
        full_time_result,

        CASE
            WHEN half_time_result = 'HOME_WINNING'
                 AND full_time_result = 'AWAY_WIN'
                THEN 'AWAY_COMEBACK'

            WHEN half_time_result = 'AWAY_WINNING'
                 AND full_time_result = 'HOME_WIN'
                THEN 'HOME_COMEBACK'

            ELSE 'NO_COMEBACK'
        END AS comeback_result

    FROM match_results
)

SELECT
    comeback_result,
    COUNT(*) AS match_count,
    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage_of_matches
FROM comebacks
GROUP BY comeback_result
ORDER BY match_count DESC;

--- 9.lead protection 

WITH match_results AS (
    SELECT
        match_id,

        CASE
            WHEN home_score_halftime > away_score_halftime THEN 'HOME_LEADING'
            WHEN home_score_halftime < away_score_halftime THEN 'AWAY_LEADING'
            ELSE 'DRAW'
        END AS half_time_result,

        CASE
            WHEN home_score > away_score THEN 'HOME_WIN'
            WHEN home_score < away_score THEN 'AWAY_WIN'
            ELSE 'DRAW'
        END AS full_time_result

    FROM matches
),

lead_results AS (
    SELECT
        match_id,
        half_time_result,
        full_time_result,

        CASE
            WHEN half_time_result = 'HOME_LEADING'
                 AND full_time_result = 'HOME_WIN'
                THEN 'HOME_PROTECTED_LEAD'

            WHEN half_time_result = 'HOME_LEADING'
                 AND full_time_result = 'DRAW'
                THEN 'HOME_LOST_LEAD_TO_DRAW'

            WHEN half_time_result = 'HOME_LEADING'
                 AND full_time_result = 'AWAY_WIN'
                THEN 'HOME_LOST_LEAD_TO_LOSS'

            WHEN half_time_result = 'AWAY_LEADING'
                 AND full_time_result = 'AWAY_WIN'
                THEN 'AWAY_PROTECTED_LEAD'

            WHEN half_time_result = 'AWAY_LEADING'
                 AND full_time_result = 'DRAW'
                THEN 'AWAY_LOST_LEAD_TO_DRAW'

            WHEN half_time_result = 'AWAY_LEADING'
                 AND full_time_result = 'HOME_WIN'
                THEN 'AWAY_LOST_LEAD_TO_LOSS'
        END AS lead_outcome

    FROM match_results

    WHERE half_time_result <> 'DRAW'
)

SELECT
    lead_outcome,
    COUNT(*) AS match_count,

    ROUND(
        COUNT(*) * 100.0
        / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage

FROM lead_results

GROUP BY lead_outcome

ORDER BY match_count DESC;

---10. most common score line in the season 

SELECT
    home_score || '-' || away_score AS scoreline,
    COUNT(*) AS match_count,

    ROUND(
        COUNT(*) * 100.0
        / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage_of_matches

FROM matches

GROUP BY
    home_score,
    away_score

ORDER BY
    match_count DESC;

--- 11.match day trend through out the season 

WITH matchday_stats AS (
    SELECT
        matchday,

        COUNT(*) AS total_matches,

        SUM(home_score + away_score) AS total_goals,

        ROUND(
            AVG(home_score + away_score),
            2
        ) AS average_goals,

        SUM(
            CASE
                WHEN home_score > away_score THEN 1
                ELSE 0
            END
        ) AS home_wins,

        SUM(
            CASE
                WHEN home_score = away_score THEN 1
                ELSE 0
            END
        ) AS draws,

        SUM(
            CASE
                WHEN home_score < away_score THEN 1
                ELSE 0
            END
        ) AS away_wins

    FROM matches

    GROUP BY matchday
)

SELECT
    matchday,
    total_matches,
    total_goals,
    average_goals,
    home_wins,
    draws,
    away_wins,

    ROUND(
        total_goals * 100.0
        / SUM(total_goals) OVER (),
        2
    ) AS percentage_of_season_goals

FROM matchday_stats

ORDER BY matchday;

---12. kick off time analysis

WITH match_start_categories AS (
    SELECT
        match_id,
        match_start_time,

        CASE
            WHEN match_start_time < TIME '13:00:00'
                THEN 'EARLY_KICK_OFF'

            WHEN match_start_time < TIME '16:00:00'
                THEN 'TRADITIONAL_AFTERNOON'

            WHEN match_start_time < TIME '19:00:00'
                THEN 'LATE_KICK_OFF'

            ELSE 'EVENING_NIGHT'
        END AS kickoff_category,

        home_score,
        away_score

    FROM matches
),

kickoff_stats AS (
    SELECT
        kickoff_category,
        match_start_time,

        COUNT(*) AS total_matches,

        SUM(home_score + away_score) AS total_goals,

        ROUND(
            AVG(home_score + away_score),
            2
        ) AS average_goals,

        SUM(
            CASE
                WHEN home_score > away_score THEN 1
                ELSE 0
            END
        ) AS home_wins,

        SUM(
            CASE
                WHEN home_score = away_score THEN 1
                ELSE 0
            END
        ) AS draws,

        SUM(
            CASE
                WHEN home_score < away_score THEN 1
                ELSE 0
            END
        ) AS away_wins

    FROM match_start_categories

    GROUP BY
        kickoff_category,
        match_start_time
)

SELECT
    kickoff_category,
    match_start_time,
    total_matches,
    total_goals,
    average_goals,
    home_wins,
    draws,
    away_wins,

    ROUND(
        home_wins * 100.0 / total_matches,
        2
    ) AS home_win_percentage,

    ROUND(
        draws * 100.0 / total_matches,
        2
    ) AS draw_percentage,

    ROUND(
        away_wins * 100.0 / total_matches,
        2
    ) AS away_win_percentage

FROM kickoff_stats

ORDER BY
    CASE kickoff_category
        WHEN 'EARLY_KICK_OFF' THEN 1
        WHEN 'TRADITIONAL_AFTERNOON' THEN 2
        WHEN 'LATE_KICK_OFF' THEN 3
        WHEN 'EVENING_NIGHT' THEN 4
    END,
    match_start_time;

--- 13. referee outcome analysis
WITH referee_results AS (
    SELECT
        r.referee_name,
        r.nationality,

        CASE
            WHEN m.home_score > m.away_score THEN 'HOME_WIN'
            WHEN m.home_score < m.away_score THEN 'AWAY_WIN'
            ELSE 'DRAW'
        END AS match_result,

        m.home_score,
        m.away_score

    FROM matches m

    JOIN referees r
        ON m.referee_id = r.referee_id
),

referee_stats AS (
    SELECT
        referee_name,
        nationality,

        COUNT(*) AS matches_officiated,

        SUM(
            CASE
                WHEN match_result = 'HOME_WIN' THEN 1
                ELSE 0
            END
        ) AS home_wins,

        SUM(
            CASE
                WHEN match_result = 'DRAW' THEN 1
                ELSE 0
            END
        ) AS draws,

        SUM(
            CASE
                WHEN match_result = 'AWAY_WIN' THEN 1
                ELSE 0
            END
        ) AS away_wins,

        ROUND(
            AVG(home_score + away_score),
            2
        ) AS average_goals

    FROM referee_results

    GROUP BY
        referee_name,
        nationality
)

SELECT
    referee_name,
    nationality,
    matches_officiated,
    home_wins,
    draws,
    away_wins,
    average_goals,

    ROUND(
        home_wins * 100.0 / matches_officiated,
        2
    ) AS home_win_percentage,

    ROUND(
        draws * 100.0 / matches_officiated,
        2
    ) AS draw_percentage,

    ROUND(
        away_wins * 100.0 / matches_officiated,
        2
    ) AS away_win_percentage

FROM referee_stats

ORDER BY matches_officiated DESC;


--- 14. team concsistency 

WITH team_results AS (

    
    SELECT
        home_team_id AS team_id,

        CASE
            WHEN home_score > away_score THEN 'WIN'
            WHEN home_score = away_score THEN 'DRAW'
            ELSE 'LOSS'
        END AS result

    FROM matches

    UNION ALL

    
    SELECT
        away_team_id AS team_id,

        CASE
            WHEN away_score > home_score THEN 'WIN'
            WHEN away_score = home_score THEN 'DRAW'
            ELSE 'LOSS'
        END AS result

    FROM matches
),

team_consistency AS (
    SELECT
        team_id,

        COUNT(*) AS matches_played,

        SUM(
            CASE
                WHEN result = 'WIN' THEN 1
                ELSE 0
            END
        ) AS wins,

        SUM(
            CASE
                WHEN result = 'DRAW' THEN 1
                ELSE 0
            END
        ) AS draws,

        SUM(
            CASE
                WHEN result = 'LOSS' THEN 1
                ELSE 0
            END
        ) AS losses

    FROM team_results

    GROUP BY team_id
)

SELECT
    t.team_name,
    tc.matches_played,
    tc.wins,
    tc.draws,
    tc.losses,

    ROUND(
        tc.wins * 100.0 / tc.matches_played,
        2
    ) AS win_percentage

FROM team_consistency tc

JOIN teams t
    ON tc.team_id = t.team_id

ORDER BY
    win_percentage DESC;


--- 15. longest unbeating and winning streaks 

--- 15. longest unbeating and winning streaks

WITH team_results AS (

    SELECT
        match_id,
        home_team_id AS team_id,
        matchday,
        match_date,

        CASE
            WHEN home_score > away_score THEN 'W'
            WHEN home_score = away_score THEN 'D'
            ELSE 'L'
        END AS result

    FROM matches

    UNION ALL

    SELECT
        match_id,
        away_team_id AS team_id,
        matchday,
        match_date,

        CASE
            WHEN away_score > home_score THEN 'W'
            WHEN away_score = home_score THEN 'D'
            ELSE 'L'
        END AS result

    FROM matches
),

streak_groups AS (
    SELECT
        *,

        SUM(
            CASE
                WHEN result = 'L' THEN 1
                ELSE 0
            END
        ) OVER (
            PARTITION BY team_id
            ORDER BY match_date
        ) AS unbeaten_group,

        SUM(
            CASE
                WHEN result <> 'W' THEN 1
                ELSE 0
            END
        ) OVER (
            PARTITION BY team_id
            ORDER BY match_date
        ) AS winning_group

    FROM team_results
),

unbeaten_lengths AS (
    SELECT
        team_id,
        unbeaten_group,
        COUNT(*) AS unbeaten_length
    FROM streak_groups
    WHERE result <> 'L'
    GROUP BY team_id, unbeaten_group
),

winning_lengths AS (
    SELECT
        team_id,
        winning_group,
        COUNT(*) AS winning_length
    FROM streak_groups
    WHERE result = 'W'
    GROUP BY team_id, winning_group
),

team_streaks AS (
    SELECT
        u.team_id,
        MAX(u.unbeaten_length) AS longest_unbeaten_streak,
        MAX(w.winning_length) AS longest_winning_streak
    FROM unbeaten_lengths u
    JOIN winning_lengths w ON u.team_id = w.team_id
    GROUP BY u.team_id
)

SELECT
    t.team_name,
    ts.longest_unbeaten_streak,
    ts.longest_winning_streak

FROM team_streaks ts

JOIN teams t
    ON ts.team_id = t.team_id

ORDER BY
    ts.longest_unbeaten_streak DESC,
    ts.longest_winning_streak DESC;