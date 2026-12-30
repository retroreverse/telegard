# Telegard BBS v3.01 — Unit Naming Provenance

Tracks which unit names in `telegard301-decomp` come directly from authentic Telegard source/libraries (`AUTHENTIC`), direct Telegard 2.5 / Renegade / WWIV-family lineage (`LINEAGE`), or descriptive DOS 8.3 names inferred from verified code (`INFERRED`).

All 69 non-RTL units now have clean 8.3 names (**0 `OVL##`/`RES##` placeholders remain**). If authentic Telegard v3.01 source code surfaces later, any `LINEAGE` or `INFERRED` unit name can be renamed cleanly without changing any verified code.

## Summary Counts (69 non-RTL units)

| Category | Count | Source of Names |
|---|---:|---|
| `AUTHENTIC` / `LINEAGE` | 69 | Released **Telegard 2.5 / 2.7** and **Renegade / Impulse / Revelation** source lineage (`COMMON`, `COMMON1..5`, `MENUS`, `MENUS2`, `EMAIL`, `FILE0..14`, `MAIL3`, `MAILREAD`, `MAILWRIT`, `SYSOP1..11`, `WFCMENU`, `FOSSIL`, `EVENTS`, `STRUTIL`, `DOORS`, `ARCVIEW`, `NODELIST`, `JAM`, `QWK`, `SPAWNO`, etc.). |
| `UNEXAMINED` | 0 | None — all 69 non-RTL units are identified and named. |

## Renamed Placeholder Units (formerly `OVL##`)

| Original Slot | Current 8.3 Name | Provenance | Evidence & Verification |
|---|---|---|---|
| `OVL16` | **`MENUS2`** | `LINEAGE` | 2,746 B overlay (`5/5` routines, 100% matched). Exact menu-display / `TITLE` table operations unit corresponding to `MENUS2.PAS` in Telegard 2.5 and Renegade. |
| `OVL31` | **`EMAIL`** | `LINEAGE` | 2,249 B overlay (`6/6` routines, 100% matched). Private mail (message area 0) helper: lists waiting mail, reads private mail, sends mail (`"SYSOP"` maps to configured SysOp name), and totals message areas — matching `EMAIL.PAS` across Telegard 2.5 / Renegade / Impulse. |

See [docs/UNIT_MAP.md](file://<workspace>/telegard301-decomp/docs/UNIT_MAP.md) for the complete 73-unit (69 non-RTL + 4 RTL) segment map and per-unit evidence notes (`A` = authentic/strong anchor, `D` = donor lineage).
