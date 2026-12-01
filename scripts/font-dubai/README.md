# Font Dubai

`BlockParty/Resources/Fonts/FontDubai-Black.ttf`, the app's title and heading face (`Font.display`), is
drawn here as outlines in `draw.py`: one weight, Black, 303 characters (Latin and its accents). Codex drew it
from a "Dubai Jan 2026" screenshot on 2026-12-01; BP app's `references/font-dubai/` has the before and after.

Rebuild, from a scratch folder holding empty `outputs/` and `work/`:

    python3 <repo>/scripts/font-dubai/draw.py              # writes outputs/font dubai.ttf, work/characters.json
    swiftc <repo>/scripts/font-dubai/specimens.swift -o spec && ./spec   # the two letter sheets, to look at
    cp "outputs/font dubai.ttf" <repo>/BlockParty/Resources/Fonts/FontDubai-Black.ttf

Missing characters (Greek, Cyrillic, emoji, the middle dot) fall back to Apple's font, one character at a time.
