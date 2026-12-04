# Fake user generator in SQL (Task 6)

A small web app that shows random fake users: name, address, coordinates, height, weight, eye color, phone and e-mail.

All data is generated inside PostgreSQL by stored functions. Python only asks the database for one batch of users and shows the table.

- Database: PostgreSQL 18 (Neon)
- App: Python, Streamlit, psycopg

A note about the word "procedure": in PostgreSQL a routine that returns a value or rows is made with `create function`. A `procedure` cannot return a table. So every routine here is a stored function.

## Quick start

```sql
select * from fake_users('en_US', 42, 0);
```

The arguments are the locale, the seed and the batch number. The first 3 of the 10 rows:

| user_number | full_name | address | latitude | longitude | height_cm | weight_kg | eye_color | phone | email |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Melody D. Kennedy | 418 Zamora Lane Apt. 215, South Alexandria, NV 45216 | 29.42804 | -161.60917 | 156 | 50.5 | brown | 135-584-3003 | melody.kennedy43@outlook.com |
| 2 | Nichole Doris Andrade | 590 Mcintosh Cove Apt. 34, Moorefort, KY 64944 | 17.29816 | 71.64031 | 169 | 79.3 | hazel | (987) 558-4398 | nichole_andrade@yahoo.com |
| 3 | Donald Morris | 779 Taylor Spring, Mejiaburgh, MT 72692 | 15.63290 | 2.86179 | 189 | 60.7 | blue | 471-673-4651 | donaldmorris48@gmail.com |

The same arguments always give the same users, on any computer.

## How the data stays the same

PostgreSQL's own `random()` gives a new number on every call, so it cannot be used here. With `setseed()` the numbers come as one long row, and to see batch 500 we would have to make all the batches before it.

This library does not use a row of numbers. Every random number has an address with four parts:

| part | meaning | example |
|---|---|---|
| `locale` | the locale code | `'en_US'` |
| `seed` | the seed from the user | `42` |
| `n` | the number of the user, counted from 0 | `17` |
| `tag` | a short name of the value | `'gender'`, `'last_name'`, `'height'` |

`random_uniform` puts the four parts into one text, takes the md5 hash of it and turns the start of the hash into a number between 0 and 1. All other functions are built on this one.

Because of this:

- the same locale, seed and user number always give the same user;
- user 5000 can be made without making users 0 to 4999 first;
- two functions that ask for the same address get the same number. For example, `fake_email` asks for the first name of user `n` again and gets the same name that `fake_full_name` used. This is why the e-mail fits the name.

The user number comes from the batch: `n = batch * batch_size + position in the batch`. So `fake_users('en_US', 42, 1, 3)` returns users 4, 5 and 6, and they are the same people as rows 4 to 6 of `fake_users('en_US', 42, 0, 6)`.

## Tables

| table | columns | what is in it |
|---|---|---|
| `locales` | `code`, `name` | one row per supported locale; the app reads it to fill the locale list |
| `lookup` | `locale`, `category`, `idx`, `value` | all words and all format patterns of all locales |
| `lookup_size` | `locale`, `category`, `size` | a materialized view: how many values every locale and category has |

There is one `lookup` table for all locales, not one table per language. `idx` counts 0, 1, 2 ... inside one locale and category. A random pick makes a number from 0 to `size - 1` and takes the row with this `idx`.

A value that is written several times in a category is picked more often. This is how weights work. Example: in `en_US`, `eye_color` has 20 rows: brown 9 times, blue 5, hazel 3, green 2, gray 1.

The data now:

| category | en_US | de_DE | what it is |
|---|---|---|---|
| `first_name_m` | 322 | 994 | first names of men |
| `first_name_f` | 381 | 1003 | first names of women |
| `last_name` | 1000 | 1394 | last names |
| `title_m`, `title_f` | 10, 10 | 11, 11 | titles (Mr., Dr., Herr, Frau ...) |
| `name_format` | 12 | 12 | patterns of the full name |
| `address` | 9 | 10 | patterns of the address |
| `street` | 5 | 7 | patterns of the street name |
| `street_suffix` | 180 | 15 | Street, Avenue ... / straße, weg ... |
| `city` | 6 | 392 | en_US: patterns, de_DE: real city names |
| `city_prefix`, `city_suffix` | 7, 18 | - | parts of US city names |
| `state` | 51 | - | US state codes |
| `postcode` | 5 | 1 | digit patterns |
| `building_number` | 11 | 10 | digit patterns |
| `phone` | 11 | 11 | patterns of the phone number |
| `email_domain` | 15 | 18 | gmail.com, gmx.de ... |
| `email_format` | 12 | 12 | patterns of the e-mail address |
| `eye_color` | 20 | 20 | eye colors |

### The pattern language

A pattern is a text with three special signs:

| sign | becomes |
|---|---|
| `{category}` | a random value of this category in the same locale; the value can be a pattern too |
| `#` | a digit from 0 to 9 |
| `%` | a digit from 1 to 9, so a number does not start with 0 |

Some patterns from the table:

| locale | category | pattern |
|---|---|---|
| en_US | address | `{building_number} {street}, {city}, {state} {postcode}` |
| en_US | address | `PO Box %###, {city}, {state} {postcode}` |
| en_US | street | `{last_name} {street_suffix}` |
| en_US | city | `{city_prefix} {last_name}{city_suffix}` |
| en_US | phone | `(%##) %##-#### x%##` |
| de_DE | address | `{street} {building_number}a, {postcode} {city}` |
| de_DE | street | `{first_name_m}-{last_name}-Straße` |
| de_DE | phone | `+49 (0) %## #######` |

The formats of names, addresses, phones and e-mails are data, not code. A new format is one new row in `lookup`.

### How to add a locale

1. Add one row to `locales`.
2. Add rows for the new locale to `data/lookup.csv`. The SQL code asks for these categories by name: `first_name_m`, `first_name_f`, `last_name`, `title_m`, `title_f`, `name_format`, `address`, `phone`, `email_format`, `eye_color`. All other categories are needed only if the patterns of the locale use them.
3. Run `python load_lookup.py`.

No SQL code changes. The new locale appears in the app by itself.

## Functions

All functions start with the same arguments:

| argument | type | meaning |
|---|---|---|
| `locale` | text | locale code from the `locales` table |
| `seed` | bigint | any whole number |
| `n` | bigint | number of the user, counted from 0 |
| `tag` | text | name of the random value (only in the random and pattern functions) |

### Random numbers (`sql/02_random.sql`)

#### `random_uniform(locale, seed, n, tag)` returns double precision

A number from 0 (included) to 1 (not included).

How it works:

1. The arguments become one text, for example `en_US:42:1:test`.
2. `md5` of this text is `8aa8d85d1788c12182ffb46bae010633`.
3. The first 13 hex characters (`8aa8d85d1788c`) are 52 bits. They are read as a whole number.
4. The number is divided by 2^52 = 4503599627370496. The result is always below 1.

```sql
select random_uniform('en_US', 42, 1, 'test');   -- 0.5416388728404256
```

#### `random_int(locale, seed, n, tag, low, high)` returns integer

A whole number from `low` to `high`, both included: `low + floor(u * (high - low + 1))`, where `u` is `random_uniform`.

```sql
select random_int('en_US', 42, 1, 'dice', 1, 6);   -- 4
```

#### `random_normal(locale, seed, n, tag, mean, deviation)` returns double precision

A number with normal distribution. It uses the Box-Muller transform. Two uniform numbers `u1` and `u2` (tags `tag:a` and `tag:b`) give one standard normal number:

```
z = sqrt(-2 * ln(1 - u1)) * cos(2 * pi * u2)
result = mean + deviation * z
```

`1 - u1` is used because `u1` can be 0, and `ln(0)` does not exist.

```sql
select round(random_normal('en_US', 42, 1, 'height', 170, 8)::numeric, 2);   -- 175.03

-- check: 200000 values with mean 170 and deviation 8
select round(avg(x)::numeric, 2), round(stddev(x)::numeric, 2)
from (select random_normal('en_US', 1, n, 'x', 170, 8) as x from generate_series(1, 200000) n) t;
-- 170.01 | 8.01
```

#### `random_pick(locale, seed, n, tag, category)` returns text

One random value of a category from `lookup`: the row with `idx = floor(u * size)`. It returns NULL when the locale has no such category.

```sql
select random_pick('de_DE', 42, 1, 'who', 'last_name');   -- Rudolf
```

### Patterns (`sql/03_patterns.sql`)

#### `fill_digits(locale, seed, n, tag, pattern)` returns text

Goes through the pattern character by character. `#` becomes a digit 0-9, `%` becomes a digit 1-9, all other characters stay. Every digit has its own random number (tag `tag:#position`).

```sql
select fill_digits('en_US', 42, 1, 'test', '(%##) %##-####');   -- (546) 603-7064
```

#### `fill_pattern(locale, seed, n, tag, pattern)` returns text

Replaces every `{category}` with a random value of this category and then calls `fill_digits`. A picked value can have its own `{category}` parts, so the function repeats until no `{...}` is left. Every pick has its own random number (tags `tag:1`, `tag:2` ...). If a category does not exist in the locale, the function stops with an error that names the category.

The steps of one call, `fill_pattern('en_US', 42, 1, 'test', '{address}')`:

```
start:  {address}
step 1: PO Box %###, {city}, {state} {postcode}
step 2: PO Box %###, {last_name}{city_suffix}, {state} {postcode}
step 3: PO Box %###, Kidd{city_suffix}, {state} {postcode}
step 4: PO Box %###, Kiddfurt, {state} {postcode}
step 5: PO Box %###, Kiddfurt, NV {postcode}
step 6: PO Box %###, Kiddfurt, NV #####
digits: PO Box 1377, Kiddfurt, NV 39017
```

The function works with any text:

```sql
select fill_pattern('de_DE', 42, 1, 'test', 'Hallo {first_name_f} {last_name} aus {city}, Tel. {phone}');
-- Hallo Edelgard Nemeth aus Kronach, Tel. 0469 3468004
```

### Fields of one user (`sql/04_fields.sql`)

Every function here takes `(locale, seed, n)` and returns one field of user `n`.

| function | returns | how it is made |
|---|---|---|
| `fake_gender` | `'m'` or `'f'` | uniform number below 0.5 is `'m'` |
| `fake_first_name` | text | pick from `first_name_m` or `first_name_f`, by gender |
| `fake_middle_name` | text | a second pick from the same list |
| `fake_last_name` | text | pick from `last_name` |
| `fake_full_name` | text | one `name_format` pattern with the name parts in it |
| `fake_address` | text | `fill_pattern` with `{address}` |
| `fake_phone` | text | `fill_pattern` with `{phone}` |
| `fake_email` | text | one `email_format` pattern with the name of the same user |
| `fake_latitude` | numeric | see "Coordinates" below |
| `fake_longitude` | numeric | see "Coordinates" below |
| `fake_height_cm` | integer | normal distribution |
| `fake_weight_kg` | numeric | from height and a normal body mass index |
| `fake_eye_color` | text | pick from `eye_color` |

```sql
select fake_gender('en_US', 42, 0), fake_first_name('en_US', 42, 0), fake_middle_name('en_US', 42, 0),
       fake_last_name('en_US', 42, 0), fake_full_name('en_US', 42, 0);
-- f | Melody | Denise | Kennedy | Melody D. Kennedy
```

#### Names

`fake_full_name` picks one pattern from `name_format` and puts the parts of the user's name into it: `{title}`, `{first}`, `{middle}`, `{middle_initial}`, `{last}`. The title comes from `title_m` or `title_f`, by gender.

The patterns and how often they are in the table (out of 12 rows):

| en_US | rows | de_DE | rows |
|---|---|---|---|
| `{first} {last}` | 5 | `{first} {last}` | 5 |
| `{first} {middle} {last}` | 2 | `{title} {first} {last}` | 3 |
| `{first} {middle_initial}. {last}` | 2 | `{first} {middle} {last}` | 2 |
| `{title} {first} {last}` | 2 | `{first}-{middle} {last}` | 1 |
| `{title} {first} {middle} {last}` | 1 | `{title} {first} {middle} {last}` | 1 |

To change how names look, change these rows. In a test with 20000 en_US users there were 19946 different full names.

#### Addresses and phones

`fake_address` and `fake_phone` only call `fill_pattern` with `{address}` and `{phone}`. All variations are rows of the `address`, `street`, `city` and `phone` categories.

```sql
select fake_address('en_US', 42, 0);   -- 418 Zamora Lane Apt. 215, South Alexandria, NV 45216
select fake_address('de_DE', 42, 0);   -- Reinthalerweg 23a, 41184 Peine
select fake_phone('en_US', 42, 0), fake_phone('de_DE', 42, 0);   -- 135-584-3003 | +49 (0) 576 6140302
```

#### E-mail

`email_part(name)` makes a name fit for an e-mail address: lower case, German letters written with two letters, only a-z left.

```sql
select email_part('Jürgen'), email_part('Groß'), email_part('Hans-Peter');   -- juergen | gross | hanspeter
```

`fake_email` picks one pattern from `email_format`, puts `{first}`, `{first_initial}` and `{last}` of the same user into it and calls `fill_pattern` for the domain and the digits.

```sql
select fake_email('en_US', 42, 0), fake_email('de_DE', 42, 0);
-- melody.kennedy43@outlook.com | heinzpeterprenner94@gmx.de
```

#### Coordinates: uniform on the sphere

Two uniform numbers for latitude and longitude would not be uniform on the sphere. The circles of latitude are small near the poles, so the points would be too close to each other there.

On a sphere the area between two latitudes depends on the difference of their sines. So the sine of the latitude must be uniform, not the latitude:

```
latitude  = asin(2 * u1 - 1)     in degrees, from -90 to 90
longitude = 360 * u2 - 180       from -180 to 180
```

Both are rounded to 5 digits after the point.

```sql
select fake_latitude('en_US', 42, 0), fake_longitude('en_US', 42, 0);   -- 29.42804 | -161.60917

-- check with 200000 points: half of the sphere is between -30 and 30 degrees (sin 30 = 0.5),
-- and (1 - sin 60) / 2 = 0.067 of it is above 60 degrees
select round(avg((abs(lat) < 30)::int)::numeric, 3), round(avg((lat > 60)::int)::numeric, 3)
from (select fake_latitude('en_US', 1, n) as lat from generate_series(1, 200000) n) t;
-- 0.500 | 0.067
```

#### Height, weight, eye color

- Height: `random_normal` with mean 178 cm for men and 165 cm for women, deviation 7 cm, rounded to whole centimetres.
- Weight: a body mass index with normal distribution (mean 25, deviation 3.2, not below 17) times the height in metres squared. So tall people are heavier.
- Eye color: a pick from `eye_color`; the weights are in the table.

```sql
select fake_height_cm('en_US', 42, 0), fake_weight_kg('en_US', 42, 0), fake_eye_color('en_US', 42, 0);
-- 156 | 50.5 | brown
```

### One batch (`sql/05_users.sql`)

#### `fake_users(locale, seed, batch, batch_size default 10)` returns a table

| argument | type | meaning |
|---|---|---|
| `locale` | text | locale code |
| `seed` | bigint | seed |
| `batch` | integer | number of the batch, counted from 0 |
| `batch_size` | integer | users in one batch, 10 if not given |

It makes the user numbers `batch * batch_size` ... `batch * batch_size + batch_size - 1` and calls the field functions for each of them. The columns are `user_number` (starts at 1), `full_name`, `address`, `latitude`, `longitude`, `height_cm`, `weight_kg`, `eye_color`, `phone`, `email`.

```sql
select * from fake_users('de_DE', 7, 3);          -- users 31 to 40 for seed 7
select * from fake_users('en_US', 42, 0, 1000);   -- the first 1000 users in one call
```

## The app

`main.py` reads the locales from the `locales` table, shows a locale list, a seed field and a "Next batch" button, and runs one query:

```sql
select * from fake_users(%s, %s, %s, %s)
```

The batch number is kept in the session. A new locale or a new seed starts again from the first batch.

## Benchmark

`python benchmark.py` generates 10000 users for every locale with one `fake_users` call and measures the time until all rows are in Python.

Result on the free Neon plan, measured from my laptop:

| locale | users | seconds | users/second |
|---|---|---|---|
| de_DE | 10000 | 7.6 | 1313 |
| en_US | 10000 | 9.1 | 1104 |

Every random pick is one small query on the `lookup` table, and one user needs about 20 picks. This keeps the functions small and easy to change, but it is not the fastest way. `en_US` is slower because its address patterns need more picks.

## Files

| file | what it does |
|---|---|
| `sql/01_tables.sql` | tables and the materialized view |
| `sql/02_random.sql` | random numbers |
| `sql/03_patterns.sql` | pattern functions |
| `sql/04_fields.sql` | one function per field |
| `sql/05_users.sql` | `fake_users` |
| `data/lookup.csv` | all words and patterns: locale, category, value |
| `apply_sql.py` | runs all files of `sql/` in name order |
| `load_lookup.py` | loads `data/lookup.csv` into the `lookup` table |
| `query.py` | runs one query from the terminal |
| `benchmark.py` | measures users/second |
| `main.py` | the Streamlit app |
| `db.py` | opens the database connection for the scripts |

## Set up from zero

1. Create a PostgreSQL database.
2. Create `.streamlit/secrets.toml` with one line: `DATABASE_URL = "postgresql://..."`. This file is not in the repository.
3. `pip install -r requirements.txt`
4. `python apply_sql.py`
5. `python load_lookup.py`
6. `python -m streamlit run main.py`

## Where the words come from

The lists of first names, last names, street suffixes, US states and German cities are taken from the open-source Faker package for Python (MIT licence), locales en_US and de_DE. The German last names also include the lists of de_AT and de_CH. The format patterns and the small weighted lists (titles, eye colors, e-mail domains, phone formats) are written by hand.

## Known limits

- City, state and postcode are picked separately, so a US address can have a state and a ZIP code that do not match in real life.
- US city names are made from name parts and are not real cities. German cities are real.
- Every name in a list has the same chance. Real names are not equally common.
- Height and weight use the same numbers for both locales.
- The optional Markov chain text generator is not implemented.