-- Every function here makes one field of user number n.
-- The same (locale, seed, n) always gives the same value.

create or replace function fake_gender(locale text, seed bigint, n bigint)
returns text
language sql immutable
as $$
    select case when random_uniform(locale, seed, n, 'gender') < 0.5 then 'm' else 'f' end
$$;

create or replace function fake_first_name(locale text, seed bigint, n bigint)
returns text
language sql stable
as $$
    select random_pick(locale, seed, n, 'first_name', 'first_name_' || fake_gender(locale, seed, n))
$$;

create or replace function fake_middle_name(locale text, seed bigint, n bigint)
returns text
language sql stable
as $$
    select random_pick(locale, seed, n, 'middle_name', 'first_name_' || fake_gender(locale, seed, n))
$$;

create or replace function fake_last_name(locale text, seed bigint, n bigint)
returns text
language sql stable
as $$
    select random_pick(locale, seed, n, 'last_name', 'last_name')
$$;

-- Picks one name format of the locale and puts the name parts into it.
create or replace function fake_full_name(locale text, seed bigint, n bigint)
returns text
language plpgsql stable
as $$
declare
    result text := random_pick(locale, seed, n, 'name_format', 'name_format');
    middle text := fake_middle_name(locale, seed, n);
begin
    result := replace(result, '{title}', random_pick(locale, seed, n, 'title', 'title_' || fake_gender(locale, seed, n)));
    result := replace(result, '{first}', fake_first_name(locale, seed, n));
    result := replace(result, '{middle_initial}', left(middle, 1));
    result := replace(result, '{middle}', middle);
    result := replace(result, '{last}', fake_last_name(locale, seed, n));
    return result;
end
$$;

create or replace function fake_address(locale text, seed bigint, n bigint)
returns text
language sql stable
as $$
    select fill_pattern(locale, seed, n, 'address', '{address}')
$$;

create or replace function fake_phone(locale text, seed bigint, n bigint)
returns text
language sql stable
as $$
    select fill_pattern(locale, seed, n, 'phone', '{phone}')
$$;

-- A name as it can stand in an e-mail address: lower case, only the letters a-z.
-- Jürgen -> juergen, Groß -> gross, Hans-Peter -> hanspeter
create or replace function email_part(name text)
returns text
language sql immutable
as $$
    select regexp_replace(lower(
               replace(replace(replace(replace(replace(replace(replace(
                   translate(name, 'éèáëï', 'eeaei'),
                   'ä', 'ae'), 'ö', 'oe'), 'ü', 'ue'), 'Ä', 'Ae'), 'Ö', 'Oe'), 'Ü', 'Ue'), 'ß', 'ss')),
           '[^a-z]', '', 'g')
$$;

-- The e-mail is made from the first and last name of the same user.
create or replace function fake_email(locale text, seed bigint, n bigint)
returns text
language plpgsql stable
as $$
declare
    result text := random_pick(locale, seed, n, 'email_format', 'email_format');
    first_part text := email_part(fake_first_name(locale, seed, n));
begin
    result := replace(result, '{first_initial}', left(first_part, 1));
    result := replace(result, '{first}', first_part);
    result := replace(result, '{last}', email_part(fake_last_name(locale, seed, n)));
    return fill_pattern(locale, seed, n, 'email', result);
end
$$;

-- A point that is uniformly distributed on the sphere:
-- the sine of the latitude is uniform between -1 and 1, the longitude is uniform between -180 and 180.
create or replace function fake_latitude(locale text, seed bigint, n bigint)
returns numeric
language sql immutable
as $$
    select round(degrees(asin(2 * random_uniform(locale, seed, n, 'latitude') - 1))::numeric, 5)
$$;

create or replace function fake_longitude(locale text, seed bigint, n bigint)
returns numeric
language sql immutable
as $$
    select round((360 * random_uniform(locale, seed, n, 'longitude') - 180)::numeric, 5)
$$;

-- Height is normal: mean 178 cm for men and 165 cm for women, deviation 7 cm.
create or replace function fake_height_cm(locale text, seed bigint, n bigint)
returns integer
language sql immutable
as $$
    select round(random_normal(locale, seed, n, 'height', case fake_gender(locale, seed, n) when 'm' then 178 else 165 end, 7))::integer
$$;

-- Weight comes from a normal body mass index (mean 25, deviation 3.2, not below 17): weight = index * height in metres squared.
create or replace function fake_weight_kg(locale text, seed bigint, n bigint)
returns numeric
language sql immutable
as $$
    select round((greatest(random_normal(locale, seed, n, 'bmi', 25, 3.2), 17) * (fake_height_cm(locale, seed, n) / 100.0) ^ 2)::numeric, 1)
$$;

create or replace function fake_eye_color(locale text, seed bigint, n bigint)
returns text
language sql stable
as $$
    select random_pick(locale, seed, n, 'eye_color', 'eye_color')
$$;