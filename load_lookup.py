import csv

from db import connect

# Read the file and give every value its position (idx) inside its locale and category.
rows = []
next_idx = {}
with open("data/lookup.csv", encoding="utf-8", newline="") as file:
    for line in csv.DictReader(file):
        key = (line["locale"], line["category"])
        idx = next_idx.get(key, 0)
        next_idx[key] = idx + 1
        rows.append((line["locale"], line["category"], idx, line["value"]))

with connect() as connection:
    # Empty the table first, so the script gives the same result every time it runs.
    connection.execute("truncate lookup")
    with connection.cursor().copy("copy lookup (locale, category, idx, value) from stdin") as copy:
        for row in rows:
            copy.write_row(row)
    connection.execute("refresh materialized view lookup_size")
    print(len(rows), "rows loaded")
    for locale, categories, values in connection.execute(
            "select locale, count(*), sum(size) from lookup_size group by locale order by locale"):
        print(locale, categories, "categories,", values, "values")