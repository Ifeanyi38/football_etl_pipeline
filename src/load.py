import os
from sqlalchemy import create_engine
from dotenv import load_dotenv
from transform import transform_matches


load_dotenv()

DB_USER = os.getenv("DB_USER")
DB_PASSWORD = os.getenv("DB_PASSWORD")
DB_HOST = os.getenv("DB_HOST")
DB_PORT = os.getenv("DB_PORT")
DB_NAME = os.getenv("DB_NAME")

# create a connection using the prefilled information in .env file 
def get_engine():
    connection_string = f"postgresql://{DB_USER}:{DB_PASSWORD}@{DB_HOST}:{DB_PORT}/{DB_NAME}"
    engine = create_engine(connection_string)
    return engine


# function for loading the data into postgres 

def load_dataframe(df, table_name, engine):
    df.to_sql(table_name, engine, if_exists='append', index=False)
    print(f"Loaded {len(df)} rows into {table_name}")



# the main function that will call the loading function
# loded in order of PK and FK to aviod postgres returning error

def load_all(filepath):
    engine = get_engine()
    matches, teams, referees = transform_matches(filepath)

    load_dataframe(teams, 'teams', engine)
    load_dataframe(referees, 'referees', engine)
    load_dataframe(matches, 'matches', engine)




if __name__ == "__main__":
    load_all("data/raw/pl_matches_2025.json")