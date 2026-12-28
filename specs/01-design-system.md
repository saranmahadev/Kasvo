# Design system

Source of truth for colours: `lib/design/tokens.dart`. Font: Inter (bundled, SIL Open Font License).

| Token | Light | Dark | Use |
|---|---|---|---|
| ground | `#F5F7F2` | `#0E1512` | screen background |
| surface | `#FFFFFF` | `#17211D` | cards |
| surfaceAlt | `#EDF2EC` | `#1F2C27` | keypad extras, inputs |
| hairline | `#DDE5DF` | `#2C3D36` | dividers |
| ink | `#123C32` | `#E7F1EC` | text |
| inkMuted | `#4A6159` | `#A3B8AF` | secondary text |
| action / onAction | `#123C32` / `#FFFFFF` | `#55B89A` / `#08231C` | main buttons |
| accent / onAccent | `#55B89A` / `#0C2B23` | `#55B89A` / `#08231C` | highlights, save |
| link | `#1D6B53` | `#7FD0B5` | links, positive amounts |
| tint | `#E3F2EC` | `#1D382F` | notes, selected nav |
| hero / onHero | `#123C32` / `#FFFFFF` | `#123C32` / `#FFFFFF` | the daily amount card |
| warn / warnTint | `#9A3D1B` / `#FBEAE2` | `#F2A98A` / `#3D251B` | owed by you, warnings |

Palette given by the owner: primary `#123C32`, secondary `#1D6B53`, accent `#55B89A`, background `#F5F7F2`, surface `#FFFFFF`.

## Rules
- Accent is a fill, never text on a light surface.
- Text contrast is at least 4.5:1 in both themes (tested).
- Touch targets at least 48 dp.
- No shadows for hierarchy in dark; lighter surfaces instead.
- Every destructive action has undo.
