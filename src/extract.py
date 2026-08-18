import os
import json
import requests
from dotenv import load_dotenv

#loads FOOTBALL_API_KEY from .env file to the virtual enviroment
load_dotenv()

API_KEY = os.getenv("FOOTBALL_API_KEY")
HEADERS = {"X-Auth-Token": API_KEY}
MATCHES_URL = "https://api.football-data.org/v4/competitions/PL/matches"

# calls the api and sends only 2025/2026 season 
def fetch_matches(season):
    response = requests.get(MATCHES_URL, headers=HEADERS, params={"season": season})
    #safeguard: dont trust the response if the status code is above 200 
    response.raise_for_status()
    return response.json()

# save the file to data/raw folder if it doesnt exist yet
def save_raw(data, filename):
    os.makedirs("data/raw", exist_ok=True)
    filepath = os.path.join("data", "raw", filename)
    with open(filepath, "w") as f:
        json.dump(data, f, indent=2)
    return filepath


if __name__ == "__main__":
    season = 2025
    data = fetch_matches(season)
    filepath = save_raw(data, f"pl_matches_{season}.json")
    #to confirm if complete data was return since a pl season has 
    #380 game we would expect to see count:380
    print(f"Saved {len(data['matches'])} matches to {filepath}")
    print("resultSet:", data["resultSet"])