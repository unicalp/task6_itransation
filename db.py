import tomllib

import psycopg


def connect():
    # The connection string has the database password in it.
    # It lives only in .streamlit/secrets.toml, and that file is not in git.
    with open(".streamlit/secrets.toml", "rb") as file:
        url = tomllib.load(file)["DATABASE_URL"]
    return psycopg.connect(url)