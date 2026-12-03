-- One batch of fake users.
-- User number n = batch * batch_size + position in the batch, so every user has a fixed place:
-- the same locale, seed and place always give the same user.
create or replace function fake_users(locale text, seed bigint, batch integer, batch_size integer default 10)
returns table (
    user_number bigint,
    full_name text,
    address text,
    latitude numeric,
    longitude numeric,
    height_cm integer,
    weight_kg numeric,
    eye_color text,
    phone text,
    email text
)
language sql stable
as $$
    select n + 1,
           fake_full_name(locale, seed, n),
           fake_address(locale, seed, n),
           fake_latitude(locale, seed, n),
           fake_longitude(locale, seed, n),
           fake_height_cm(locale, seed, n),
           fake_weight_kg(locale, seed, n),
           fake_eye_color(locale, seed, n),
           fake_phone(locale, seed, n),
           fake_email(locale, seed, n)
    from generate_series(batch::bigint * batch_size, batch::bigint * batch_size + batch_size - 1) as n
$$;