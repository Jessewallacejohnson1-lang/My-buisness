#!/usr/bin/env python3
"""Point the samples' logos at the files Storage still has: in sample-answers.json and in the app's Swift samples.

  sample_pictures.py            rewrites the stale names
  sample_pictures.py --check    changes nothing; exits 1 when any is stale
  sample_pictures.py selftest

A logo publish (BP app logo-3d) names its files anew and deletes the version before last, so the samples' names go
dead. Each sample launch then asked Storage for 146 missing logos at once, which filled the live database's
connections (BP app backlog 149, 2026-12-28). Run it after a logo publish. It reads the live places with the app's
public key and changes only a file's name, so the samples keep their words, places and dates.
"""
import json, re, sys, urllib.request
from pathlib import Path

APP = Path(__file__).resolve().parent.parent / 'BlockParty'
# <place>/logo-1a2b3c4d.webp or pin-1a2b3c4d.png, the slash escaped or not: the publish's own names have 8 letters; a
# place-photos logo has 10 and stays.
NAME = re.compile(r'([\w-]+)(\\*/)((logo|pin)-[0-9a-f]{8}\.(?:webp|png))\b')


def live():
    """{(place's folder, 'logo' or 'pin'): its file's name now}, from the live places rows."""
    config = (APP / 'Backend/SupabaseConfig.swift').read_text()
    key, host = re.search(r'publishableKey = "([^"]+)"', config)[1], re.search(r'https://\w+\.supabase\.co', config)[0]
    rows = []
    while True:  # the API sends 1,000 rows at most
        ask = urllib.request.Request(f'{host}/rest/v1/places?select=logo_url,logo:search_logo->>url&order=id&limit=1000'
                                     f'&offset={len(rows)}', headers={'apikey': key})
        page = json.load(urllib.request.urlopen(ask, timeout=30))
        rows += page
        if len(page) < 1000:
            break
    found = [NAME.search(url) for r in rows for url in (r['logo_url'], r['logo']) if url]
    return {(m[1], m[4]): m[3] for m in found if m}


def fresh(text, now):
    """(`text` with each logo's name as `now` has it, how many changed). One `now` doesn't know keeps its name."""
    stale = 0

    def name(m):
        nonlocal stale
        new = now.get((m[1], m[4]), m[3])
        stale += new != m[3]
        return m[1] + m[2] + new
    return NAME.sub(name, text), stale


def selftest():
    now = {('a', 'logo'): 'logo-22222222.webp', ('a', 'pin'): 'pin-33333333.png'}
    text = r'x\/a\/logo-11111111.webp" "t/a/pin-33333333.png" "a/logo-1111111111.webp" "gone/logo-11111111.webp'
    out, n = fresh(text, now)
    assert n == 1 and out == text.replace(r'a\/logo-11111111', r'a\/logo-22222222'), out
    assert fresh(out, now) == (out, 0)
    print('2 passed, 0 failed')


if __name__ == '__main__':
    if sys.argv[1:] == ['selftest']:
        sys.exit(selftest())
    check, now, total = sys.argv[1:] == ['--check'], live(), 0
    assert len(now) > 100, f'only {len(now)} live logos read: nothing changed'
    for file in [APP / 'Resources/Fixtures/sample-answers.json', *sorted(APP.rglob('*.swift'))]:
        text, n = fresh(was := file.read_text(), now)
        if n and not check:
            file.write_text(text)
        if n:
            print(f'{file.relative_to(APP)}: {n}')
        total += n
    print(f'{total} stale logos' + ('' if check else ' pointed at the live files'))
    sys.exit(1 if total and check else 0)
