DROP TABLE IF EXISTS matches CASCADE;
DROP TABLE IF EXISTS referees CASCADE;
DROP TABLE IF EXISTS teams CASCADE;

CREATE TABLE teams (
    team_id INT PRIMARY KEY,
    team_name VARCHAR(100) NOT NULL,
    short_name VARCHAR(50),
    tla VARCHAR(10)
);

CREATE TABLE referees (
    referee_id INT PRIMARY KEY,
    referee_name VARCHAR(100) NOT NULL,
    nationality VARCHAR(50)
);

CREATE TABLE matches (
    match_id INT PRIMARY KEY,
    matchday INT,
    match_date DATE NOT NULL,
    match_start_time TIME,
    home_team_id INT REFERENCES teams(team_id),
    away_team_id INT REFERENCES teams(team_id),
    referee_id INT REFERENCES referees(referee_id),
    home_score INT,
    away_score INT,
    home_score_halftime INT,
    away_score_halftime INT,
    winner VARCHAR(20)
);