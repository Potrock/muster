# How Muster looks

Muster is a calm place to read what agents did and to say what happens next. The page is plain paper.
What floats over it is a thin sheet with a hairline and a soft shadow. Colour is kept for two things:
**teal is what you can do, gold is what needs you.** Fill and space set things apart before a line
does. The mark and those two colours are the identity; everything else keeps quiet so they are seen.

The values live in `app/src/theme.blood` and nowhere else. `look_tests` in `app` and `phone` hold them to this page.

## Materials

| What | Mac | iPhone |
|---|---|---|
| Behind the sidebar | The desktop, blurred by the system, under our own colour at 88% light, 84% dark | Solid |
| Pages, cards, code, diffs, requests for permission | Solid, always | Solid, always |
| Composer, bars, round buttons in a header | 92% light, 94% dark, blurred | iOS's own Liquid Glass, clear in light, 70% `afloat` in dark |
| Menus, sheets | 92% light, 94% dark, blurred | Solid |
| Under what floats | The page fades out over 28 points, then a solid floor | It fades over 26 points and on under the upper 45% of the glass, then the same floor |

- Nothing may need the blur to be read. The library skips it in some frames, and in the iPhone
  simulator it was not there at all, so words showed through as ghosts. The phone does not use it: its
  glass is a view of iOS between the page and the words on the glass.
- The window uses the system's behind-window blur (`frost`), not its newer glass, which takes in nothing from
  behind a window. macOS mixes the window with the desktop differently from how the library mixes colours, and light
  colours came out white; `beyond` in `theme.blood` makes up for it. Check a change here over a real desktop,
  because pictures cannot show it.
- Glass on the phone is neutral: no colour of ours, no rim, no ring in teal while somebody types. What is
  chosen on it is a wash of ink at 7%. A hint on glass is in `soft`, since what passes beneath takes a little.
- The page has to fade under the glass. Left whole, its words could be read behind the labels, and a teal
  bubble coloured the composer.
- Before iOS 26, and in the drawn pictures of `phone/pictures`, all of this is solid.
- The library's own `glass` style is not used. It cannot cast a shadow, and it glows in the colour of its edge.
- A sheet with much to read, such as the model menu, is solid (`dense`).

## Colour

| Role | Light | Dark | For |
|---|---|---|---|
| `ground` | F0F3F4 | 0E1315 | Behind everything |
| `pane` | FFFFFF | 15191B | Where pages are read |
| `raised` | FFFFFF | 1B2022 | A card, with a hairline |
| `afloat` | FFFFFF | 20272A | What floats |
| `sunken` | a wash | a wash | Code, fields, choices |
| `text`, `soft`, `faint` | 122023, 45555A, 526166 | E9EEEF, B0BBBE, A2ADB0 | Reading, second, least |
| `accent` | 006E83 | 4FCAD6 | What you can do |
| `amber` | 8A5200 | F0B95A | What needs you, and nothing else |
| `red`, `green` | C02439, 086E4D | FF8A90, 58D3A2 | Failed or removed, passed or added |

All text is at least 4.5 to 1 on what it is written on, `faint` too. Over the window's glass that is
worked out with a middle grey behind it, which is about what the system's blur makes of a black or a white desktop. The place you are in is marked in ink, not in teal.

## Type, space and shape

- **Sizes:** 11 badge, 12 label, 13 row, 15 reading, 18 a card's title, 26 a page's. The phone sets its
  own, larger, and follows the size chosen in iOS.
- **Weights:** regular to read, medium for one step more, semibold for titles. One step at a time.
- **Space:** 4 within a group, 8 between parts, 16 to 20 inside a card, 28 or more between groups.
- **Radii nest:** an inner corner is the outer one less the space between. Window pane 12, rows 8,
  quotes 10 to 12, cards 16 to 20, sheets 18, composer 23 (27 on the phone) around a round button.
- **Height:** only what floats has a real shadow (28 blur, 8 down, 13% light, 45% dark). The inbox card
  in hand has a small one.
- **Icons:** one line, 1.65 on a grid of 24, with round corners, in `soft`; in `text` when chosen.

## When there is little room, or nothing

- **Words that share a line share it fairly.** The short ones stay whole and the longest is cut first. A
  sentence that does not fit is left out, never cut. Choices go on to a new row. `parts.blood` does all three.
- A test draws every page of the Mac app in its smallest window with very long names, and no words may
  leave the box they are in.
- **An empty page** says what would be there: an icon in a quiet circle, a few words, one sentence.
- A window too narrow for the list and the text of a file shows one of them at a time.

## Motion

Things move only when somebody did something. Sheets and notices fade in and a switch slides, with the
library's own short curves, a quarter of a second or so. The one thing that turns is the ring on a
thread whose agent is working. A window where nobody works asks for no frames.

## When somebody asks for less

- **Reduce Transparency:** on the Mac the system makes the window's glass solid by itself, and all the rest is
  already nearly or wholly solid. The iPhone app draws its solid sheets instead of glass.
- **Increase Contrast:** the library does not tell the Mac app. This is why the ordinary colours pass without
  it. On the iPhone, quiet words are one step stronger, lines are four times as strong and glass gets an edge.
- **Reduce Motion:** the library does not tell the Mac app. The iPhone app passes it on. Little moves in either.

The iPhone app follows all three while it runs.

## Do and don't

- Do let space and fill separate. Don't put a box in a box in a box.
- Do give a group one filled teal button at most. Don't colour an icon to decorate it.
- Do show failures in red where they happened, unopened. Don't fade or shorten a request for permission.
- Do fade a page out under a bar. Don't let words show through one.
- Don't add a size, a grey or a radius to one screen. Change it here, or use what is here.
