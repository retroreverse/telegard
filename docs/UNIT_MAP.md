# Telegard 3.01 unit map

The June 29, 1996 distribution contains a 110,928-byte MZ executable and a 639,597-byte separate FBOV overlay file. There are the main program, 14 resident unit segments (including 4 Borland RTL units), and 58 overlay payloads. The MZ has 2,593 relocations and a $28A0-byte header. DGROUP starts at load paragraph $1750, file offset $19DA0. The main stack starts at load address `24F8:88B8` before DOS applies the load segment.

## Startup and toolchain

Turbo Pascal emits three consecutive far calls at the MZ entry `0000:0EB7`. The prologue for the Pascal program body starts immediately after them.

| Call site | Target | Initialization |
|---|---|---|
| `0000:0EB7` | `1572:0000` | `SYSTEM` sets DS to $1750 and initializes the heap and DOS interrupt handlers. |
| `0000:0EBC` | `1510:000D` | `CRT` sets up video and binds the standard text files. |
| `0000:0EC1` | `1380:0C13` | `FOSSIL` initializes serial and environment state and installs an `ExitProc` hook. |
| `0000:0EC6` | Program body | Environment detection, overlay initialization, configuration, and BBS dispatch. |

The init-chain scanner counts initialization routines. Units with no initialization body can still contribute resident code or FBOV stubs. Telegard calls the stock overlay manager in its program body, including `OvrInit('TELEGARD.OVR')`, `OvrSetBuf(75000)`, `OvrSetRetry(25000)`, and conditionally `OvrInitEMS`. The overlays are called through the EXE's `INT 3Fh` stubs. The paragraph of an overlay below identifies its resident stub, and its size is the sidecar payload size. Resident sizes are paragraph extents. Bootstrap symbol sizes often reach the next exported entry and can include data or internal routines.

The Telegard 2.5 ancestor in the supplied `ex_tgsrc` directory starts in `BBS.PAS`. Its `uses` and `{$O Unit}` directives show the same broad arrangement of resident shared code and overlaid BBS functions. It uses `{$A+,B+,D-,E+,F+,I+,L-,N-,O+,R-,S+,V-}` in the main program, and marks `COMMON.PAS` non-overlayable. Telegard 1.6's file named `TELEGARD.PAS` in the corpus is a screen drawing fragment. The 2.5 `BBS.PAS` supplies the relevant startup and error-handler comparison.

The supplied October 30, 1992 TP 7.00 retail compiler and `TURBO.TPL` reproduce both initial source matches. A retail probe gives the same CRT initialization and public entry offsets, and the RTL comparator accounts for all 1,568 target bytes including 1 byte of paragraph padding. The probe also reproduces the DOS and OVERLAY public routines used to identify their segments. Its smaller caller links a different subset of the DOS and SYSTEM routines.

| Switch | Evidence from 3.01 |
|---|---|
| `$A+` | `BASECODE.DecodeName` requires the even stack location of its local word and string temporaries. `$A-` shifts them by one byte. The developer-kit file record sizes still agree with the target under `$A+`. |
| `$B+` | Boolean expressions such as the two empty-string tests in overlay 14 evaluate both sides. |
| `$F+` | Resident and overlay entry points return with `RETF`, and cross-unit callers use far calls. The rebuilt BASECODE uses `$F+`. |
| `$G-` | Representative compiler-generated code uses the 8086 form to push constants, such as `mov ax,$0400; push ax` in the block-copy overlay. Switches can vary by unit and external assembly has its own conventions. |
| `$I-` | Several file paths call `IOResult` directly after I/O. Other paths call the RTL I/O checker, consistent with local switches. |
| `$O+` | The 58 overlays are enabled for overlay linking. The program and resident units load from the EXE. |
| `$R-`, `$S-` | No generated range or stack checks in the matched BASECODE functions. CRT and OVERLAY contain their own explicit stack checks. |
| `$D`, `$E`, `$L`, `$N`, `$V` | No release-wide values established from these probes. |

## Segment ownership

**R** identifies a name corroborated by the RTL, distribution, or a matched library donor. **D** is a lineage-based filename with corresponding target functionality. **A** is a descriptive working alias. **U** retains a bootstrap name. A donor filename does not establish the original 3.01 unit spelling by itself. The [lineage map](LINEAGE_MAP.md) retains the original bootstrap IDs and string evidence.

| Bootstrap | Registry ID | Paragraph | Bytes | Evidence |
|---|---|---:|---:|---|
| `TELEGARD` | `TELEGARD` | `0000` | 8,400 | R. Distribution executable and program entry at $0EB7. |
| `RES00` | `COMMON` | `021D` | 19,904 | D. Ancestor shared BBS I/O and session functions. Target has OpenFile, console output, timeouts, and ACS helpers. |
| `RES01` | `STRUTIL` | `072B` | 5,984 | A. String, parsing, case conversion, and keyboard-token helpers. |
| `RES02` | `MENUS` | `08A7` | 11,904 | D. Menu parser and command dispatch. Donor semicmd text and target .MNU and FIRSTCMD. |
| `RES03` | `BBSUTIL` | `0C2F` | 16,560 | A. Shared BBS utilities with numbered language strings and configuration helpers. |
| `RES04` | `EVENTS` | `103A` | 1,984 | A. Day and time scheduling, event table stride $55, and per-node event selection. |
| `RES05` | `BASECODE` | `10BF` | 608 | A. Base conversion and name decoding. Both routines use the 46-byte table at DS:$0CDC. |
| `RES06` | `SPAWNO` | `110C` | 4,640 | R. The author’s public package contains the original v4.12 Pascal object. The linked code agrees at all bytes outside OMF fixups. |
| `RES07` | `SYSOPLOG` | `122E` | 1,568 | A. SYSOP.LOG and LPT1–3 destinations. |
| `RES08` | `TIMEJUNK` | `1290` | 3,840 | D. Ancestor datetime utility name. Target calls DOS GetDate/GetTime and uses the three numeric date formats. |
| `RES09` | `FOSSIL` | `1380` | 3,136 | A. INT 14h FOSSIL services, plus DOS/multitask detection and an ExitProc hook. |
| `RES10` | `OVERLAY` | `1444` | 1,872 | R. TP 7.00 OvrInit, OvrSetBuf, OvrSetRetry and OvrInitEMS references align. |
| `RES11` | `DOS` | `14B9` | 1,392 | R. TP 7.00 DosVersion, GetDate, GetTime, SetFAttr, GetEnv and Intr. |
| `RES12` | `CRT` | `1510` | 1,568 | R. TP 7.00 video/keyboard code and CRT initialization at $000D. |
| `SYSTEM` | `SYSTEM` | `1572` | 7,648 | R. First call at startup, DGROUP assignment and Borland copyright. |
| `OVL00` | `LOGON1` | `020D` | 11,550 | D. Login, password inquiry, and carrier-loss handling. |
| `OVL01` | `NEWUSERS` | `0210` | 3,233 | D. NEWUSER and NEWUSER1 templates, new account entry. |
| `OVL02` | `INIT` | `0213` | 8,782 | D. First-run installation, creates the paths and extracts the distribution files. |
| `OVL03` | `UNPACK` | `0216` | 4,634 | A. TWS distribution extraction and validation. |
| `OVL04` | `INITP` | `0219` | 25,821 | D. Runtime options, task/node selection, and startup file preparation. |
| `OVL05` | `COMMON1` | `06F9` | 7,931 | D. Password checks, area compression, chat capture, local shell. |
| `OVL06` | `COMMON2` | `0700` | 13,913 | D. SysOp hotkeys, trapping, screen capture, time adjustment. |
| `OVL07` | `WFCMENU` | `0705` | 15,421 | D. Waiting-for-callers screen, modem status, statistics and local commands. |
| `OVL08` | `COMMON3` | `0709` | 9,220 | D. Shared formatting, display and input. Ancestor COMMON3 is a donor candidate. |
| `OVL09` | `FILEUTIL` | `0713` | 11,263 | A. FILE_ID.DIZ, TESTINFO.DAT and image format helpers. |
| `OVL10` | `SQUISH` | `071C` | 12,070 | A. Squish message backend with .SQD and .MSI references. |
| `OVL11` | `FILEQUE` | `0723` | 8,949 | A. UPLOAD.QQD/DOWNLOAD.QQD and per-user queue files. |
| `OVL12` | `SCRIPT` | `08A1` | 12,387 | A. Script command interpreter with IFNOT/ENDIF and a script reference file. |
| `OVL13` | `SYSOP7` | `08A4` | 16,025 | D. Menu editor with menu/command editing. |
| `OVL14` | `SHORTMSG` | `0B8F` | 1,080 | A. Short-message UI and recipient lookup, identified from numbered language prompts and delivery call. |
| `OVL15` | `MISCX` | `0B92` | 6,944 | D. Daily stats, bulletins and BBS list. |
| `OVL16` | `MENUS2` | `0B96` | 2,746 | U. Low-level table operations and TITLE field. |
| `OVL17` | `FILETEST` | `0B9A` | 6,675 | A. Upload test/virus scan and failure log. |
| `OVL18` | `SYSOP2` | `0B9D` | 3,179 | D. System Configuration menu dispatch and settings groups. |
| `OVL19` | `NODEEDIT` | `0BA0` | 5,069 | A. Node Manager. |
| `OVL20` | `SYSOP10` | `0BA3` | 6,383 | D. Voting Question Manager, donor initvotes strings. |
| `OVL21` | `SYSOP1` | `0BA6` | 8,370 | D. Protocol definition editor and .PDF import/export. |
| `OVL22` | `LANGEDIT` | `0BA9` | 5,096 | A. Language Manager. |
| `OVL23` | `SYSOP9` | `0BAC` | 14,910 | D. File Area Manager. Lineage points to ancestor file-base editor. |
| `OVL24` | `SYSOP6` | `0BAF` | 6,657 | D. Event Manager and donor event-editor text. |
| `OVL25` | `GROUPED` | `0BB2` | 2,340 | A. Group Manager. |
| `OVL26` | `ARCEDIT` | `0BB5` | 6,127 | A. Archive definition editor and .ADF import/export. Related to sibling SYSOP2K and ancestor SYSOP2FA. |
| `OVL27` | `SYSOPCFG` | `0BB8` | 52,963 | A. Configuration submenus including site info, modem and limits. |
| `OVL28` | `SYSOP8` | `0BBF` | 19,640 | D. Message Area Manager. |
| `OVL29` | `DEFIMPRT` | `0BC3` | 3,927 | A. Archive/protocol/modem definition parser. |
| `OVL30` | `AUTOMSG` | `0BC6` | 2,286 | A. AUTOMSG.DAT viewer and editor. |
| `OVL31` | `EMAIL` | `0BC9` | 2,249 | U. Several user-facing routines with language prompts and a SYSOP string. |
| `OVL32` | `MAIL3` | `0BCD` | 16,726 | D. Message extraction/forwarding and posting. Ancestor MAIL3 has only a weak anchor. |
| `OVL33` | `SYSOP3` | `0BD1` | 26,320 | D. User manager and validation levels. |
| `OVL34` | `QWK` | `0BD5` | 15,917 | A. QWK packet construction and reply import. |
| `OVL35` | `SYSOP21` | `0BD8` | 3,284 | D. Numeric range settings with sibling text anchors. |
| `OVL36` | `MAILREAD` | `0BDE` | 7,396 | A. Message reading, scanning and file posting. |
| `OVL37` | `MAILWRIT` | `0BE3` | 32,032 | A. Message composition, cross-posting and full-screen editor. |
| `OVL38` | `FILETAG` | `0BE9` | 11,303 | A. File tagging, download password and TAGHELP. |
| `OVL39` | `FILEEDIT` | `0BEF` | 13,919 | A. Upload processing and file maintenance, description and image metadata. |
| `OVL40` | `FILE1` | `0BFA` | 23,853 | D. File transfers and upload/download logs. Exact ancestor split is uncertain. |
| `OVL41` | `SYSOP11` | `0BFF` | 10,539 | D. SysOp logs and assorted system information. |
| `OVL42` | `ARCVIEW` | `0C05` | 10,154 | D. Archive method strings shared with Renegade ARCVIEW and Telegard FILE4. |
| `OVL43` | `MISC1` | `0C0B` | 16,578 | D. Paging, time bank, voting and VOTES.TXT generation. |
| `OVL44` | `MSGKLUDG` | `0C12` | 5,192 | A. Message kludge parsing and SEEN-BY. Illusion MKMSGJAM is the donor anchor. |
| `OVL45` | `GROUPS` | `0C18` | 4,216 | A. Group selection, CTRL-key macros. |
| `OVL46` | `DOORS` | `0C1D` | 9,879 | D. Door files, DOS shell and swap handling. |
| `OVL47` | `MSGBASE` | `0C22` | 4,832 | A. Shared message backend logic with .MSI and REALNAME. |
| `OVL48` | `NODELIST` | `0C2C` | 3,565 | A. NODELIST.IDX and NODELIST.DAT lookup. |
| `OVL49` | `CUSER` | `10B6` | 15,524 | D. User settings, password, language and mail forwarding. |
| `OVL50` | `LANGUAGE` | `10B9` | 1,315 | A. .TGL language file loader/default language. |
| `OVL51` | `PROTLIST` | `10BC` | 793 | A. Print/select available transfer protocols using PROTUL/PROTDL. |
| `OVL52` | `JAM` | `10E5` | 7,025 | A. JAM backend and mail semaphore files. |
| `OVL53` | `FILECOPY` | `10EC` | 1,548 | A. Block copy/move with optional progress and cross-drive fallback. |
| `OVL54` | `DOSFILE` | `10EF` | 5,284 | A. DOS file/path helpers and directory creation. |
| `OVL55` | `MSGCTRL` | `10F5` | 5,180 | A. Message control lines, path, SEEN-BY and origin formatting. |
| `OVL56` | `LOGON2` | `10FE` | 17,333 | D. Area/file/QWK indexes and IEMSI negotiation. Related to Renegade LOGON. |
| `OVL57` | `CRC32` | `1109` | 1,080 | R. Renegade CRC32.ASM and CRC32.OBJ match all 1,080 bytes. |

## Globals and file formats

`COMMON.PAS` provides the initial shared declarations. `TGRECORD.INC` is the original developer-kit `TELEGARD.INC` from `tgdev301.zip`, copied byte-for-byte, including DOS line endings. The 2.5 COMMON establishes the ancestor's shared-state organization, while the developer kit supplies the 3.01 record types. The data layout in `re/dseg.toml` derives from the executable. The Pascal declarations are a partial reconstruction, and their addresses will depend on the final link order.

A TP 7.00 size probe reported `SizeOf(ConfigRec) = 7076`, `SizeOf(ConfigFile) = 128`, `SizeOf(EventRec) = 1360`, and an event record stride of 85. The configuration read in `TELEGARD:13C6` uses file variable DS:$21F4 and record DS:$45D2 after a call with the configured record size $1BA4. Event code reads the table pointer at DS:$7860 and uses the $55-byte stride. The registry also includes the initial path variables, FOSSIL state, and confirmed RTL anchors.

## Verified source matches

Run from the project root.

```sh
export EXHUME_CONFIG="$PWD/exhume.toml"
python3 <workspace>/tools/match.py BASECODE -v
python3 <workspace>/tools/match.py CRC32 -v
```

```text
=== BASECODE (2/2 matched, 607/607 bytes) ===
  MATCH  RadixStr                     (0002, 193B +2B pool)
  MATCH  DecodeName                   (00C3, 412B)
WHOLE UNIT MATCHES (BASECODE)
=== CRC32 (1/1 matched, 1080/1080 bytes) ===
  MATCH  UpdateCRC32                  (0400, 56B +1024B pool)
WHOLE UNIT MATCHES (CRC32)
```

`BASECODE` contains two recovered Pascal routines. `MATCHDS` is a per-unit compiler define for the isolated matcher. It reserves the missing initialized data before the table, so the two candidate drivers reference the same verified DS:$0CDC address. Both candidate EXEs also contain the correct 46 table bytes at that address. The source can compile without the define for full-program integration.

`CRC32` wraps the `UpdateCRC32` object from Renegade 1.19. The original donor `CRC32.ASM` and `CRC32.OBJ` are included so the TP toolchain can link it without TASM. The 1,024-byte table and the 56-byte routine matched. Gary S. Brown's table and Edwin T. Floyd's assembly conversion are credited in the assembly source.

The project gate passed with 2 units, 3 routines, and 1,687 bytes. Its opcode mutation test detected the altered instruction in `BASECODE.RadixStr`.

## Exhume findings and remaining work

- The isolated matcher initially classified BASECODE's references to the static lookup table as fixed operands. Pass B's variable padding leaves the typed constant at the same offset as Pass A. The per-unit `MATCHDS` layout above resolves this using the actual target address.
- Exhume's bootstrap captures overlaid entry points but most resident procedure boundaries still need individual recovery. Compiling with a routine filter still puts all registered target routines into the match driver.
- The ancestor `COMMON1` and `COMMON2` stopped at missing `MYIO.TPU`, `WFCMENU` at `INITP.TPU`, and `MISCX` at `DOORS.TPU`. Renegade `ARCVIEW` stopped at its donor-specific `Str12` type. The ancestor `TIMEJUNK` compiled as a unit, but lacks the target's Unix-time API, so the generated match driver failed.
- Telegard uses the SPAWNO routines by Ralf Brown to minimize memory use when shelling to DOS and running other programs. The author’s `SPWNO413.ZIP` contains the v4.12 Pascal `SPAWNTP.OBJ`, included here with its unmodified `SPAWNO.PAS` wrapper. All 4,007 bytes outside 628 OMF fixup bytes agree with Telegard’s 4,635-byte code extent. The 4,640-byte resident segment ends with five zero padding bytes. OMF public definitions put `Init_Spawno` at `1129h` and `Spawn` at `11CEh`. The fixup at `089Ah` confirms `spawno_error` at `DS:D50C`. [Archive and verification](SPAWNO.md)
- `ARCVIEW` now matches all 10,154 bytes. The viewer `arcview_fn_1921` contains the format detector, the entry and total printers, and six format walkers (ARC, ARJ, LZH, ZIP, ZOO, RAR) inside one `ListArchive` dispatcher. The Renegade and Insanity listers are structural donors only: Telegard's walkers read through the shared `arcview_fn_0153` wrapper, keep the entry in globals, and add RAR. Two locals in the LZH and ZOO walkers are never used but are needed for the original frame size.
- `MENUS` (12/12 routines, 11,894 bytes), `COMMON2` (22/22 routines, 13,913 bytes), `COMMON` (162/162 routines, 19,897 bytes), and `COMMON3` (27/27 routines, 9,220 bytes) now pass `WHOLE UNIT MATCHES`, bringing the clean project gate to **52 of 69** application units (`690/690` routines, `319,171/319,171` bytes).
- The incremental source hash follows `{$I}` but omits binaries referenced with `{$L}`. When changing a linked object, use a fresh match or run the gate with `--all`.

Standalone matches prove the listed units under Exhume's relocation and address checks. The original program, remaining units, and complete DGROUP layout still require reconstruction for a byte-identical EXE/OVR rebuild.
