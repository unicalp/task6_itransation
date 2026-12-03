import sys

from db import connect

# Usage: python query.py "select ..."
with connect() as connection:
    for row in connection.execute(sys.argv[1]):
        print(*row, sep=" | ")