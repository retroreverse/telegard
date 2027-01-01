# Telegard BBS v3.01 (1996-06-29)

## What This Is

Complete, byte-exact 16-bit MS-DOS Borland/Turbo Pascal source reconstruction of **Telegard BBS v3.01** (1996-06-29; `TELEGARD.EXE` + `TELEGARD.OVR`, 69/69 units, 58/58 overlays, 100% humanized). Both rebuilt binaries are 100% SHA-256 bit-identical (`750,525 / 750,525 B`, `cmp -s 0`) to the original 1996 release.

## Repository Layout

- `src/` — Reconstructed Turbo Pascal source files (`.PAS` / `.INC`).
- `vendor/` — Linked `SPAWNO` / helper objects used by `BUILD.BAT`.
- `BUILD.BAT` — Standalone MS-DOS / FreeDOS / DOSBox build script (uses `BPC.EXE` + TP 7.01 `TURBO.TPL`; outputs to `BUILD\`).
- `docs/` — Reconstruction documentation (`UNIT_MAP.md`, `LINEAGE_MAP.md`, `NAMING_PROVENANCE.md`, `RENAME_PROVENANCE.md`, `SPAWNO.md`).
- `re/` — Reverse-engineering metadata (`units.toml`, `symbols.toml`, `dseg.toml`).
- `exhume.toml` & `matched.txt` — Automated verification configuration and matched unit list.

## Toolchain
- **Compiler:** Borland Pascal 7.0 protected-mode (`BPC.EXE` + `RTM.EXE` + `DPMI16BI.OVL`) with **Turbo Pascal 7.01 `TURBO.TPL`** (`tp701-stock`)
- **Switches:** `/B` *(real-mode `TPC.EXE` runs out of 640 KB conventional memory on Telegard's 45,000-line / 69-unit build, so `BUILD.BAT` uses `BPC` by default)*

## Building Under DOS
Ensure Borland Pascal 7.0 (`BPC.EXE`, `RTM.EXE`, `DPMI16BI.OVL`, and `TURBO.TPL`) is on your `PATH` (or set `BPC=C:\BP\BIN\BPC.EXE`), then run from this directory:

```dos
BUILD.BAT
```

Outputs are written to `BUILD\TELEGARD.EXE` and `BUILD\TELEGARD.OVR` (or pass a custom output directory: `BUILD.BAT OUT`).

## Verification Status
- **Byte-exact rebuild (`cmp -s 0`):** Both `TELEGARD.EXE` (**`110,928 B`**, **`0` byte diffs**) and `TELEGARD.OVR` (**`639,597 B`**, **`0` byte diffs**) reproduce the original 1996-06-29 release binaries **100% byte-for-byte** (`750,525 / 750,525` bytes identical), verified natively in `dosbox-staging` via `BUILD.BAT`.
- **Per-unit & layout verification:** **69/69** units verified (100% humanized; all 692 generic routines & 94 generic globals renamed), **73/73 (`0` mismatches)** exact link order, **58/58** byte-exact overlays (all 35 overlay `interface` thunk tables aligned), `dgroup_para = 0x1750` exact, `{$M 35000,0,208000}` (`SS=0x24F8`, `SP=0x88B8`, `minalloc=0x22E3`, `maxalloc=0x55AB`), `2,593/2,593` relocations exact, `5,040 / 5,040` initialized DATA bytes exact, and full `55,936 B` DGROUP (`0x0000..0xDA80`) locked to **`delta = 0`**.

| Binary | Original Size | Built Size | Diffs | SHA-256 |
|---|---:|---:|---:|---|
| `TELEGARD.EXE` | 110,928 B | 110,928 B | **0** (`cmp -s 0`) | `61eb71dbb2eaf27e61d8f296d833c9719e579b664635a475d234d20b0e5caa8b` |
| `TELEGARD.OVR` | 639,597 B | 639,597 B | **0** (`cmp -s 0`) | `bf60d0f8f49b202bd55d9aaf3bf621f92ffc76f4dce810930b8ae27829ef3b4e` |

## Documentation
- [docs/UNIT_MAP.md](docs/UNIT_MAP.md)
- [docs/LINEAGE_MAP.md](docs/LINEAGE_MAP.md)
- [docs/NAMING_PROVENANCE.md](docs/NAMING_PROVENANCE.md)
- [docs/RENAME_PROVENANCE.md](docs/RENAME_PROVENANCE.md)
- [docs/SPAWNO.md](docs/SPAWNO.md)

## Running the Rebuilt Binaries

The original DOS distribution archive (`tg_301.zip`, 557,832 B) is attached to this repository's **GitHub Releases** so you have all default menus, data files, ANSI screens, and documentation needed to run the BBS. Extract `tg_301.zip` into a DOS / DOSBox directory and replace `TELEGARD.EXE` and `TELEGARD.OVR` with the freshly compiled binaries from `BUILD\`.

## Lineage & Source Provenance

- **BBS Lineage:** WWIV / Telegard lineage (`WWIV -> Telegard 2.5 -> Telegard 3.01`)
- **Surviving Original / Donor Source:** Earlier released Telegard source (`Telegard 2.5`) plus sibling lineage source (`Renegade 1.19`, `Impulse 7.1`, `Illusion 3`)
- **Original vs. Reconstructed Coverage:** 48 / 72 units (**66.7%**) match surviving earlier Telegard / lineage source; the remaining 24 / 72 units (**33.3%**) were reconstructed directly from the v3.01 binary (see [`docs/LINEAGE_MAP.md`](docs/LINEAGE_MAP.md) for the full unit-by-unit breakdown).

## Preservation & Rights Disclaimer

I claim **no ownership, copyright, or rights of any kind** over this software or this reconstructed source code. All rights remain with the original author(s) and rights holder(s).

This full decompilation is shared solely for historical preservation, education, bug fixing, and keeping decades-old software running on modern systems where the original source code is no longer publicly available. With modern LLMs, anyone can already decompile legacy binaries like this on their own—by sharing the finished reconstruction, I hope to save others from repeating the exact same compute-heavy experiments, wasting time, money, and electricity, and driving up power and GPU prices for everyone else.

- **If you are the original rights holder and lost your source code:** You are completely free to take this reconstruction and make it your own.
- **If you are the original rights holder and do not want this code hosted here:** Please contact me and I will gladly remove the reconstructed source code right away. If removed, I will replace it with a deterministic decompiler and script pipeline so that anyone who already owns an original binary can regenerate the code locally without needing an LLM—avoiding the wasted power, money, time, and hardware/energy cost of repeating the work.
