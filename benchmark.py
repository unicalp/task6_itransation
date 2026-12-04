import time

from db import connect

USERS = 10000

#Generate the same number of users for every locale and measure the time.
with connect() as connection:
    #first call only wakes the database up, it is not measured
    connection.execute("select * from fake_users('en_US', 1, 0, 10)").fetchall()
    for (locale,) in connection.execute("select code from locales order by code").fetchall():
        start = time.perf_counter()
        rows = connection.execute("select * from fake_users(%s, %s, %s, %s)", (locale, 1, 0, USERS)).fetchall()
        seconds = time.perf_counter() - start
        print(f"{locale}: {len(rows)} users in {seconds:.1f} s = {len(rows) / seconds:.0f} users/second")