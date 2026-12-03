-- Replaces every # with a digit 0-9 and every % with a digit 1-9.
create or replace function fill_digits(locale text, seed bigint, n bigint, tag text, pattern text)
returns text
language plpgsql immutable strict
as $$
declare
    result text := '';
    ch text;
begin
    for i in 1..length(pattern) loop
        ch := substr(pattern, i, 1);
        if ch = '#' then
            result := result || random_int(locale, seed, n, tag || ':#' || i, 0, 9);
        elsif ch = '%' then
            result := result || random_int(locale, seed, n, tag || ':#' || i, 1, 9);
        else
            result := result || ch;
        end if;
    end loop;
    return result;
end
$$;

-- Replaces every {category} with a random value of that category, then fills the digits.
-- A picked value can have its own {category} parts, so the loop goes on until none is left.
create or replace function fill_pattern(locale text, seed bigint, n bigint, tag text, pattern text)
returns text
language plpgsql stable strict
as $$
declare
    result text := pattern;
    token text;
    picked text;
    step integer := 0;
begin
    loop
        token := substring(result from '\{([a-z_]+)\}');
        exit when token is null;
        step := step + 1;
        picked := random_pick(locale, seed, n, tag || ':' || step, token);
        if picked is null then
            raise exception 'locale % has no values for category %', locale, token;
        end if;
        result := overlay(result placing picked from position('{' || token || '}' in result) for length(token) + 2);
    end loop;
    return fill_digits(locale, seed, n, tag, result);
end
$$;