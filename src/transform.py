import json
import pandas as pd


def load_raw_matches(filepath):
    # matches are nested under a "matches" key, not the top level
    with open(filepath) as f:
        data = json.load(f)
    return data["matches"]


def drop_constant_columns(df, exclude=None):
    # dropna=False is used here because some columns have None on every row
    # without it they will be treated as null by pandas nunique() method and they will escape
    # the functions logic
    
    exclude = exclude or []
    to_drop = [
        col for col in df.columns
        if col not in exclude and df[col].nunique(dropna=False) == 1
    ]
    return df.drop(columns=to_drop)


def rename_columns(df):
    # id to match_id on purpose, not just id  too easy to mix up
    
    return df.rename(columns={
        'id': 'match_id',
        'utcDate': 'utc_date',
        'homeTeam.id': 'home_team_id',
        'homeTeam.name': 'home_team_name',
        'homeTeam.shortName': 'home_team_short_name',
        'homeTeam.tla': 'home_team_tla',
        'awayTeam.id': 'away_team_id',
        'awayTeam.name': 'away_team_name',
        'awayTeam.shortName': 'away_team_short_name',
        'awayTeam.tla': 'away_team_tla',
        'score.winner': 'winner',
        'score.fullTime.home': 'home_score',
        'score.fullTime.away': 'away_score',
        'score.halfTime.home': 'home_score_halftime',
        'score.halfTime.away': 'away_score_halftime',
    })


def split_datetime(df):
    # keeping this UTC, not converting to local time 
    df['utc_date'] = pd.to_datetime(df['utc_date'])
    df['match_date'] = df['utc_date'].dt.date
    df['match_start_time'] = df['utc_date'].dt.time
    return df.drop(columns=['utc_date'])


def validate_matches(df):
    # fail here, loudly rather than let postgres return errors 
    # and easy to debug 

    if df['match_id'].duplicated().any():
        raise ValueError("Duplicate match_id found — cannot load into primary key")

    critical_cols = ['home_score', 'away_score', 'match_date']
    nulls = df[critical_cols].isnull().sum()
    if nulls.any():
        raise ValueError(f"Unexpected nulls found:\n{nulls[nulls > 0]}")

    print(f"Validation passed: {len(df)} matches, no duplicates, no critical nulls")
    return df

# function to get teams from our main df, and concate both
# home and away to just one dataframe  name "teams"
# drop duplicate using the team_id
def extract_teams(df):
    home = df[['home_team_id', 'home_team_name', 'home_team_short_name', 'home_team_tla']]
    home = home.rename(columns={
        'home_team_id': 'team_id',
        'home_team_name': 'team_name',
        'home_team_short_name': 'short_name',
        'home_team_tla': 'tla'
    })

    away = df[['away_team_id', 'away_team_name', 'away_team_short_name', 'away_team_tla']]
    away = away.rename(columns={
        'away_team_id': 'team_id',
        'away_team_name': 'team_name',
        'away_team_short_name': 'short_name',
        'away_team_tla': 'tla'
    })

    teams = pd.concat([home, away])
    teams = teams.drop_duplicates(subset='team_id')
    teams = teams.reset_index(drop=True)
    return teams


# extract the referees from the list of dictionaries using loop and 
# picking only the first items in the list using index[0]
# using pd.json normalise to turn the dictionary into a regular dataframe
# drop duplicates using the referee_id colunm
def extract_referees(df):
    ref_dicts = df['referees'].apply(lambda x: x[0])
    referees_raw = pd.json_normalize(ref_dicts)

    referees_raw = referees_raw.drop(columns=['type'])
    referees_raw = referees_raw.rename(columns={
        'id': 'referee_id',
        'name': 'referee_name'
    })

    referees = referees_raw.drop_duplicates(subset='referee_id')
    referees = referees.reset_index(drop=True)
    return referees



# get the clean matches df that we can load directly to postgres 
# and the relevant columns to push 

def extract_matches(df):
    df['referee_id'] = df['referees'].apply(lambda x: x[0]['id'])

    matches = df[[
        'match_id', 'matchday', 'match_date', 'match_start_time',
        'home_team_id', 'away_team_id', 'referee_id',
        'home_score', 'away_score',
        'home_score_halftime', 'away_score_halftime', 'winner'
    ]]
    return matches





#converts dataset into a dataframe  using json_normalize()
def transform_matches(filepath):
    raw_matches = load_raw_matches(filepath)
    df = pd.json_normalize(raw_matches)

    df = drop_constant_columns(df, exclude=['referees'])
    df = df.drop(columns=['homeTeam.crest', 'awayTeam.crest'])
    df = rename_columns(df)
    df = split_datetime(df)
    df = validate_matches(df)

    teams = extract_teams(df)
    referees = extract_referees(df)
    matches = extract_matches(df)

    return matches,teams,referees


if __name__ == "__main__":
    matches,teams,referees = transform_matches("data/raw/pl_matches_2025.json")
    print(matches.shape)
    print(teams.shape)
    print(referees.shape)