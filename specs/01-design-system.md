# Design system

Source of truth for colours: `lib/design/tokens.dart`. Font: Inter (bundled, SIL Open Font License).

| Token | Light | Dark | Use |
|---|---|---|---|
| ground | `#F6FAF8` | `#0C1411` | screen background |
| surface | `#FFFFFF` | `#16211D` | cards |
| hairline | `#E3ECE8` | `#28372F` | dividers |
| ink | `#10231D` | `#ECF6F2` | text |
| inkMuted | `#52665F` | `#A6BCB4` | secondary text |
| action | `#087F5B` | `#38D9A9` | main buttons |
| onAction | `#FFFFFF` | `#04231A` | on main buttons |
| accent | `#20C997` | `#38D9A9` | highlights |
| onAccent | `#04231A` | `#04231A` | on highlights |
| link | `#087F5B` | `#63E6BE` | links, money in |
| tint | `#E3F8EF` | `#153C30` | notes, selected |
| hero | `#087F5B` | `#0B6B4E` | main figure card, top |
| heroEnd | `#0A5F49` | `#08402F` | main figure card, bottom |
| onHero | `#FFFFFF` | `#FFFFFF` | on the card |
| warn | `#C2410C` | `#FFA94D` | owed by you, warnings |

Fresh green, chosen from board `V11Themes`.

Twelve category colours (`categories`): orange, green, blue, gold, purple, pink,
teal, red, indigo, cyan, brown, slate. Each is a mark and a tile behind it.

## Rules
- Accent is a fill, never text on a light surface.
- Text contrast is at least 4.5:1 in both themes (tested).
- Touch targets at least 48 dp.
- No shadows for hierarchy in dark; lighter surfaces instead.
- Every destructive action has undo.
