-- One row per supported locale. The app reads this table to fill its locale list.
create table if not exists locales (
    code text primary key,   -- for example en_US
    name text not null       -- for example English (USA)
);

insert into locales (code, name)
values ('en_US', 'English (USA)'),
       ('de_DE', 'German (Germany)')
on conflict (code) do nothing;

-- All words and format patterns of all locales are in this one table.
-- A new locale needs only new rows here, not a new table.
create table if not exists lookup (
    locale   text    not null references locales (code),
    category text    not null,   -- for example last_name, city, phone
    idx      integer not null,   -- 0, 1, 2 ... inside one locale and category
    value    text    not null,
    primary key (locale, category, idx)
);

-- How many values every locale and category has. A random pick needs this number.
create materialized view if not exists lookup_size as
select locale, category, count(*)::integer as size
from lookup
group by locale, category;

create unique index if not exists lookup_size_key on lookup_size (locale, category);