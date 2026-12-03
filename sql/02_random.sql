-- A number from 0 (included) to 1 (not included).
-- It depends only on the four arguments, so the same call always gives the same number.
create or replace function random_uniform(locale text, seed bigint, n bigint, tag text)
returns double precision
language sql immutable
as $$
    select ('x' || substr(md5(locale || ':' || seed || ':' || n || ':' || tag), 1, 13))::bit(52)::bigint / 4503599627370496.0
$$;

-- A whole number from low to high, both included.
create or replace function random_int(locale text, seed bigint, n bigint, tag text, low integer, high integer)
returns integer
language sql immutable
as $$
    select low + floor(random_uniform(locale, seed, n, tag) * (high - low + 1))::integer
$$;

-- A number with normal distribution (Box-Muller transform of two uniform numbers).
create or replace function random_normal(locale text, seed bigint, n bigint, tag text, mean double precision, deviation double precision)
returns double precision
language sql immutable
as $$
    select mean + deviation
           * sqrt(-2 * ln(1 - random_uniform(locale, seed, n, tag || ':a')))
           * cos(2 * pi() * random_uniform(locale, seed, n, tag || ':b'))
$$;

-- One random value of a category from the lookup table.
-- random_pick.locale is the argument, s.locale is the column.
create or replace function random_pick(locale text, seed bigint, n bigint, tag text, category text)
returns text
language sql stable
as $$
    select l.value
    from lookup_size s
    join lookup l on l.locale = s.locale and l.category = s.category
                 and l.idx = floor(random_uniform(random_pick.locale, seed, n, tag) * s.size)::integer
    where s.locale = random_pick.locale and s.category = random_pick.category
$$;