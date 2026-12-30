# Telegard v3.01 (1996-06-29) — Lineage Donor Map

## Donor Source Corpus
- **tg25**: `<bbs-lineage>/ex_tgsrc` — top directives: `{$A+,B+,D-,E+,F+,I+,L+,N-,O+,R-,S+,V-}` (83), `{$I-}` (6), `{$I+}` (5), `{$A+,B+,D-,E+,F+,I+,L-,N-,O+,R-,S+,V-}` (4), `{$A+,B+,D-,E+,F+,I+,L+,N-,O-,R-,S+,V-}` (3)
- **reneg119**: `<bbs-lineage>/ghrepos/GH_Reneg_119` — top directives: `{$A+,B-,D+,E-,F+,I-,L+,N-,O+,R-,S+,V-}` (61), `{$A+,B-,D-,E-,F+,I-,L-,N-,O+,R-,S+,V-}` (22), `{$A+,B-,D+,E-,F+,I-,L+,N-,O+,R-,S-,V-}` (5), `{$A+,B+,D+,E+,F+,I+,L+,N-,O+,R-,S+,V-}` (3), `{$F+}` (2)
- **imp71**: `<bbs-lineage>/srcx2/IMPULSE__imp71src.zip` — top directives: `{$A+,B+,F+,I+,L+,O+,R-,S-,V-}` (44), `{$A+,B+,D-,E+,F+,I+,L+,N-,O+,R-,S-,V-}` (12), `{$I-}` (9), `{$I+}` (9), `{$A+,B+,E+,F+,I+,L+,N-,O+,R-,S-,V-}` (6)
- **illus3**: `<bbs-lineage>/ghrepos/GH_Illusion3` — top directives: `{$D+,L+}` (86), `{$D-,L-}` (86), `{$A+,B-,E-,F+,I+,N-,O+,R-,S-,V-}` (79), `{$A+,B-,D-,E-,F+,G+,I+,L-,N-,O-,R-,S-,V-,X+}` (9), `{$I-}` (7)

## Resident & Main Program Units (6/14 with donor hits)

| Unit | Size | Strs | Suggested | Top Donor Units (hits / score) |
|------|-----:|-----:|-----------|--------------------------------|
| `TELEGARD` | 8,400 | 55 | `BBS` | `tg25:BBS.PAS` (4 / 37.21), `illus3:ill-main/ILLUSION.PAS` (4 / 33.31), `reneg119:LOGON.PAS` (2 / 15.02) |
| `RES00` | 19,904 | 2 | `—` | `tg25:SYSOP2G.PAS` (1 / 15.28), `tg25:SYSOP3.PAS` (1 / 15.28), `reneg119:SYSOP2B.PAS` (1 / 15.28) |
| `RES01` | 5,984 | 5 | `—` | `tg25:COMMON.PAS` (1 / 10.64), `reneg119:LOGON.PAS` (1 / 10.64), `reneg119:RENEMAIL.PAS` (1 / 10.64) |
| `RES02` | 11,904 | 34 | `MENUS` | `tg25:MENUS.PAS` (6 / 70.5), `imp71:IMPULSE__imp71src/MENUS.PAS` (4 / 35.99), `illus3:ill-main/Menus2.pas` (2 / 12.59) |
| `RES03` | 16,560 | 4 | `—` | `reneg119:SYSOP2J.PAS` (1 / 6.17), `reneg119:SYSOP2K.PAS` (1 / 6.17) |
| `RES04` | 1,984 | 0 | `—` | — |
| `RES05` | 608 | 0 | `—` | — |
| `RES06` | 4,640 | 2 | `—` | — |
| `RES07` | 1,568 | 4 | `—` | `tg25:DOORS.PAS` (1 / 5.7), `reneg119:BOOT.PAS` (1 / 5.7), `reneg119:DOORS.PAS` (1 / 5.7) |
| `RES08` | 3,840 | 4 | `—` | — |
| `RES09` | 3,136 | 1 | `—` | — |
| `RES10` | 1,872 | 0 | `—` | — |
| `RES11` | 1,392 | 0 | `—` | — |
| `RES12` | 1,568 | 0 | `—` | — |

## FBOV Overlay Units (42/58 with donor hits)

| Unit | Size | Strs | Suggested | Top Donor Units (hits / score) |
|------|-----:|-----:|-----------|--------------------------------|
| `OVL00` | 11,550 | 45 | `—` | `tg25:NEWUSERS.PAS` (1 / 16.44), `illus3:ill-init/INITMAIN.PAS` (2 / 11.02), `tg25:LOGON1.PAS` (1 / 8.82) |
| `OVL01` | 3,233 | 6 | `—` | `tg25:INIT.PAS` (1 / 7.98), `tg25:INIT16D3.PAS` (1 / 7.98), `tg25:INIT16E1.PAS` (1 / 7.98) |
| `OVL02` | 8,782 | 88 | `INIT` | `tg25:INIT.PAS` (5 / 26.27), `tg25:INIT16D3.PAS` (3 / 16.93), `tg25:INIT16E1.PAS` (3 / 16.93) |
| `OVL03` | 4,634 | 22 | `—` | `tg25:FILE11.PAS` (1 / 4.24), `tg25:FILE12.PAS` (1 / 4.24), `illus3:ill-main/Mfile12.pas` (1 / 4.24) |
| `OVL04` | 25,821 | 225 | `INITP` | `illus3:ill-main/INITP.PAS` (13 / 90.57), `reneg119:BOOT.PAS` (9 / 61.3), `reneg119:bootoldback.pas` (9 / 61.3) |
| `OVL05` | 7,931 | 19 | `COMMON1` | `tg25:COMMON1.PAS` (6 / 90.3), `imp71:IMPULSE__imp71src/COMMON1.PAS` (6 / 90.3), `illus3:ill-main/Chatstuf.pas` (2 / 13.19) |
| `OVL06` | 13,913 | 70 | `COMMON2` | `tg25:COMMON2.PAS` (10 / 183.52), `imp71:IMPULSE__imp71src/COMMON2.PAS` (8 / 152.29), `reneg119:COMMON2.PAS` (5 / 85.21) |
| `OVL07` | 15,421 | 99 | `—` | `illus3:ill-main/WFCMENU.PAS` (1 / 14.79), `illus3:ill-main/Sysop6.pas` (1 / 11.5), `reneg119:MULTNODE.PAS` (2 / 9.2) |
| `OVL08` | 9,220 | 3 | `—` | `tg25:COMMON.PAS` (1 / 10.64), `reneg119:LOGON.PAS` (1 / 10.64), `reneg119:RENEMAIL.PAS` (1 / 10.64) |
| `OVL09` | 11,263 | 7 | `—` | `reneg119:FILE1.PAS` (1 / 14.14), `illus3:ill-main/Mfile1.pas` (1 / 14.14), `illus3:ill-main/Msgf.pas` (1 / 14.14) |
| `OVL10` | 12,070 | 3 | `—` | `illus3:ill-main/Mkmsgjam.pas` (2 / 9.34), `reneg119:RENEMAIL.PAS` (1 / 4.41), `reneg119:RMAILWKS.PAS` (1 / 4.41) |
| `OVL11` | 8,949 | 4 | `—` | — |
| `OVL12` | 12,387 | 12 | `—` | `illus3:ill-main/Sysop3.pas` (2 / 25.14), `tg25:SYSOP2G.PAS` (1 / 15.28), `tg25:SYSOP3.PAS` (1 / 15.28) |
| `OVL13` | 16,025 | 140 | `SYSOP7` | `tg25:SYSOP7.PAS` (9 / 111.6), `imp71:IMPULSE__imp71src/SYSOP7.PAS` (8 / 88.7), `illus3:ill-main/FILEPED.PAS` (8 / 88.7) |
| `OVL14` | 1,080 | 0 | `—` | — |
| `OVL15` | 6,944 | 22 | `MISCX` | `tg25:MISCX.PAS` (6 / 90.86), `imp71:IMPULSE__imp71src/MISC5.PAS` (4 / 67.85), `tg25:MISC2.PAS` (2 / 19.27) |
| `OVL16` | 2,746 | 0 | `—` | — |
| `OVL17` | 6,675 | 3 | `—` | `tg25:ARCHIVE2.PAS` (1 / 4.11), `tg25:ARCHIVE3.PAS` (1 / 4.11), `tg25:FILE1.PAS` (1 / 4.11) |
| `OVL18` | 3,179 | 54 | `—` | `reneg119:OFFLINE.PAS` (1 / 9.86), `illus3:ill-main/Sysop10.pas` (1 / 7.4) |
| `OVL19` | 5,069 | 41 | `—` | `tg25:WFCMENU.PAS` (1 / 6.94), `illus3:ill-main/WFCMENU.PAS` (1 / 6.94), `reneg119:BULLETIN.PAS` (1 / 4.93) |
| `OVL20` | 6,383 | 45 | `—` | `tg25:INIT.PAS` (2 / 19.09), `tg25:INIT16D3.PAS` (2 / 19.09), `tg25:INIT16E1.PAS` (2 / 19.09) |
| `OVL21` | 8,370 | 83 | `SYSOP1` | `reneg119:SYSOP1.PAS` (4 / 46.31), `tg25:SYSOP1.PAS` (3 / 33.08), `imp71:IMPULSE__imp71src/SYSOP1.PAS` (3 / 33.08) |
| `OVL22` | 5,096 | 40 | `—` | — |
| `OVL23` | 14,910 | 113 | `—` | `reneg119:BOOT.PAS` (1 / 13.97), `reneg119:SYSOP9.PAS` (1 / 13.97), `reneg119:bootoldback.pas` (1 / 13.97) |
| `OVL24` | 6,657 | 59 | `SYSOP6` | `tg25:SYSOP6.PAS` (5 / 36.87), `imp71:IMPULSE__imp71src/SYSOP6.PAS` (5 / 36.87), `illus3:ill-main/Sysop6.pas` (5 / 36.87) |
| `OVL25` | 2,340 | 20 | `—` | — |
| `OVL26` | 6,127 | 64 | `SYSOP2K` | `reneg119:SYSOP2K.PAS` (3 / 31.38), `illus3:ill-main/Sysop2k.pas` (3 / 31.38), `tg25:SYSOP2FA.PAS` (2 / 20.58) |
| `OVL27` | 52,963 | 609 | `—` | `tg25:SYSOP2A.PAS` (2 / 40.39), `imp71:IMPULSE__imp71src/SYSOP2A.PAS` (3 / 38.91), `imp71:IMPULSE__imp71src/SYSOP2.PAS` (2 / 36.16) |
| `OVL28` | 19,640 | 159 | `SYSOP8` | `tg25:SYSOP8.PAS` (6 / 72.55), `imp71:IMPULSE__imp71src/SYSOP8.PAS` (6 / 72.55), `reneg119:SYSOP8.PAS` (5 / 39.01) |
| `OVL29` | 3,927 | 37 | `INITP` | `illus3:ill-main/INITP.PAS` (3 / 14.3), `reneg119:RGLNG.PAS` (2 / 10.82), `illus3:ill-main/ILLUSION.PAS` (2 / 9.64) |
| `OVL30` | 2,286 | 3 | `—` | `tg25:MAIL9.PAS` (2 / 32.22), `reneg119:AUTOMSG.PAS` (1 / 12.5), `imp71:IMPULSE__imp71src/MAIL9.PAS` (1 / 12.5) |
| `OVL31` | 2,249 | 1 | `—` | — |
| `OVL32` | 16,726 | 36 | `—` | `tg25:MAIL3.PAS` (1 / 7.4), `imp71:IMPULSE__imp71src/DOORS.PAS` (1 / 7.4), `tg25:T2T.PAS` (1 / 6.57) |
| `OVL33` | 26,320 | 249 | `SYSOP3` | `tg25:SYSOP3.PAS` (8 / 57.63), `imp71:IMPULSE__imp71src/SYSOP3.PAS` (7 / 50.24), `illus3:ill-main/Sysop3.pas` (3 / 30.0) |
| `OVL34` | 15,917 | 27 | `—` | `imp71:IMPULSE__imp71src/MAIL7.PAS` (1 / 7.4), `imp71:IMPULSE__imp71src/DOORS.PAS` (1 / 7.4) |
| `OVL35` | 3,284 | 8 | `—` | `tg25:SYSOP21.PAS` (1 / 6.17), `imp71:IMPULSE__imp71src/SYSOP21.PAS` (1 / 6.17) |
| `OVL36` | 7,396 | 16 | `—` | — |
| `OVL37` | 32,032 | 16 | `—` | `imp71:IMPULSE__imp71src/DOORS.PAS` (1 / 7.4), `tg25:MAIL1.PAS` (1 / 5.59), `reneg119:MAIL0.PAS` (1 / 5.59) |
| `OVL38` | 11,303 | 4 | `—` | — |
| `OVL39` | 13,919 | 9 | `—` | — |
| `OVL40` | 23,853 | 52 | `FILE1` | `tg25:FILE1.PAS` (3 / 18.52), `tg25:MINITERM.PAS` (2 / 17.14), `illus3:ill-main/NEWFILE.PAS` (3 / 12.64) |
| `OVL41` | 10,539 | 16 | `—` | `tg25:SYSOP11.PAS` (2 / 22.56), `imp71:IMPULSE__imp71src/SYSOP11.PAS` (1 / 16.19), `tg25:COMMON.PAS` (1 / 6.36) |
| `OVL42` | 10,154 | 41 | `ARCVIEW` | `reneg119:ARCVIEW.PAS` (20 / 119.95), `tg25:FILE4.PAS` (15 / 87.08), `tg25:IFL.INC` (13 / 76.28) |
| `OVL43` | 16,578 | 20 | `MISC1` | `tg25:MISC1.PAS` (5 / 49.18), `illus3:ill-main/Misc1.pas` (2 / 33.84), `imp71:IMPULSE__imp71src/MISC1.PAS` (2 / 22.27) |
| `OVL44` | 5,192 | 5 | `MKMSGJAM` | `illus3:ill-main/Mkmsgjam.pas` (3 / 15.92), `reneg119:RENEMAIL.PAS` (2 / 9.81), `reneg119:RMAILWKS.PAS` (2 / 9.81) |
| `OVL45` | 4,216 | 6 | `—` | — |
| `OVL46` | 9,879 | 20 | `DOORS` | `tg25:DOORS.PAS` (5 / 67.59), `illus3:ill-main/DOORS.PAS` (4 / 61.89), `imp71:IMPULSE__imp71src/DOORS.PAS` (4 / 42.92) |
| `OVL47` | 4,832 | 2 | `—` | `imp71:IMPULSE__imp71src/DOORS.PAS` (1 / 7.4), `tg25:MAIL5.PAS` (1 / 5.88), `tg25:MISC2.PAS` (1 / 5.88) |
| `OVL48` | 3,565 | 2 | `—` | — |
| `OVL49` | 15,524 | 14 | `—` | `reneg119:CUSER.PAS` (1 / 9.86), `illus3:ill-main/LOGON1.PAS` (1 / 6.57), `reneg119:DOORS.PAS` (1 / 6.57) |
| `OVL50` | 1,315 | 2 | `—` | — |
| `OVL51` | 793 | 3 | `—` | `tg25:SYSOP2G.PAS` (1 / 15.28), `tg25:SYSOP3.PAS` (1 / 15.28), `reneg119:SYSOP2B.PAS` (1 / 15.28) |
| `OVL52` | 7,025 | 2 | `—` | — |
| `OVL53` | 1,548 | 0 | `—` | — |
| `OVL54` | 5,284 | 6 | `—` | — |
| `OVL55` | 5,180 | 3 | `—` | `illus3:ill-main/Mkmsgjam.pas` (1 / 6.57), `tg25:MAIL1.PAS` (1 / 5.59), `reneg119:MAIL0.PAS` (1 / 5.59) |
| `OVL56` | 17,333 | 15 | `LOGON` | `reneg119:LOGON.PAS` (3 / 21.37) |
| `OVL57` | 1,080 | 0 | `—` | — |

## Top Routine Anchors (for Direct Drop-In & Diff)

### `TELEGARD` (program, 8,400 B) → suggested `BBS`
- `tg25:BBS.PAS:L57-136` **`ErrorHandle`** (3 hits) — `*>> Runtime error`; `*>> System error`
- `illus3:ill-main/ILLUSION.PAS:L74-148` **`ErrorHandle`** (2 hits) — `*>> Runtime error`; `CRITICAL.ERR`
- `reneg119:RGAPI.PAS:L650-716` **`InitMulti`** (2 hits) — `DESQview`; `Windows`
- `illus3:ill-main/ILLUSION.PAS:L149-374` **`MenuExec`** (2 hits) — `MAIN.MNU`; `FIRSTCMD`

### `RES02` (resident, 11,904 B) → suggested `MENUS`
- `tg25:MENUS.PAS:L291-551` **`semicmd`** (6 hits) — `+ Re-outputted VOTES.TXT`; `+ Viewed VOTES.TXT`
- `imp71:IMPULSE__imp71src/MENUS.PAS:L360-677` **`semicmd`** (4 hits) — `* Sorted files`; `* Edited files`
- `illus3:ill-main/Menus2.pas:L29-146` **`readin`** (2 hits) — `GLOBAL.MNU`; `FIRSTCMD`
- `reneg119:MENUS.PAS:L570-1050` **`DoMenuCommand`** (2 hits) — `FIRSTCMD`; `LOGOFF`

### `OVL02` (overlay, 8,782 B) → suggested `INIT`
- `tg25:INIT.PAS:L1119-1289` **`dostuff`** (3 hits) — `\MENUS\`; `\MSGS\`
- `illus3:ill-init/INITMAIN.PAS:L103-333` **`make_status_dat`** (2 hits) — `000-000-0000`; `WELCOME`
- `tg25:INIT.PAS:L325-563` **`make_status_dat`** (2 hits) — `000-000-0000`; `BULLET`
- `reneg119:BOOT.PAS:L28-811` **`FindBadPaths`** (3 hits) — `\MSGS\`; `\DATA\`
- `reneg119:INSTALL.PAS:L111-201` **`allcaps`** (3 hits) — `\MSGS\`; `\DATA\`
- `reneg119:bootoldback.pas:L28-811` **`FindBadPaths`** (3 hits) — `\MSGS\`; `\DATA\`

### `OVL04` (overlay, 25,821 B) → suggested `INITP`
- `illus3:ill-main/INITP.PAS:L266-907` **`switch`** (13 hits) — `\CRITICAL.ERR`; `\FILES\SYSOP\`
- `reneg119:BOOT.PAS:L28-811` **`FindBadPaths`** (9 hits) — `Private Messages`; `PROTOCOL.DAT`
- `reneg119:bootoldback.pas:L28-811` **`FindBadPaths`** (9 hits) — `Private Messages`; `PROTOCOL.DAT`
- `reneg119:MAINT.PAS:L554-771` **`LogoffMaint`** (4 hits) — `\CRITICAL.ERR`; `HISTORY.DAT`
- `reneg119:MAINT.PAS:L772-925` **`DailyMaint`** (3 hits) — `SHORTMSG.DAT`; `HISTORY.DAT`
- `tg25:INIT.PAS:L780-805` **`make_boards_dat`** (2 hits) — `General Messages`; `GENERAL`

### `OVL05` (overlay, 7,931 B) → suggested `COMMON1`
- `tg25:COMMON1.PAS:L292-322` **`chatfile`** (2 hits) — `Chat Capture OFF (Recorded in "`; `Chat Capture ON ("`
- `imp71:IMPULSE__imp71src/COMMON1.PAS:L204-232` **`chatfile`** (2 hits) — `Chat Capture OFF (Recorded in "`; `Chat Capture ON ("`
- `tg25:COMMON1.PAS:L518-644` **`chat`** (3 hits) — `-{ Recorded in CHAT`; `Chatted for`
- `imp71:IMPULSE__imp71src/COMMON1.PAS:L499-670` **`moveuserup`** (3 hits) — `-{ Recorded in CHAT`; `Chatted for`
- `imp71:IMPULSE__imp71src/COMMON1.PAS:L671-720` **`chat`** (3 hits) — `-{ Recorded in CHAT`; `Chatted for`
- `illus3:ill-main/Chatstuf.pas:L546-609` **`chat`** (2 hits) — `Chatted for`; `NO CARRIER`

### `OVL06` (overlay, 13,913 B) → suggested `COMMON2`
- `tg25:COMMON2.PAS:L59-327` **`skey1`** (8 hits) — `Auto chat buffering - [O]ff [S]epera`; `Activity trapping - [O]ff [S]eperate`
- `imp71:IMPULSE__imp71src/COMMON2.PAS:L151-406` **`sysopKeys`** (8 hits) — `Auto chat buffering - [O]ff [S]epera`; `Activity trapping - [O]ff [S]eperate`
- `reneg119:COMMON2.PAS:L497-851` **`SKey1`** (5 hits) — `Log options - [T]rap activity [C]hat`; `Temporary SysOp access granted.`
- `illus3:ill-main/Common2.pas:L69-385` **`skey1`** (3 hits) — `No carrier detected!`; `User keyboard OFF.`

### `OVL07` (overlay, 15,421 B) → suggested `OVL07`
- `reneg119:MULTNODE.PAS:L387-431` **`ShowRoom`** (2 hits) — `Private`; `Public`
- `illus3:ill-main/MAIL2.PAS:L53-130` **`MBaseList`** (2 hits) — `Private`; `Public`

### `OVL10` (overlay, 12,070 B) → suggested `OVL10`
- `illus3:ill-main/Mkmsgjam.pas:L839-1001` **`JamMsgObj`** (2 hits) — `MSGID:`; `REPLY:`

### `OVL12` (overlay, 12,387 B) → suggested `OVL12`
- `illus3:ill-main/Sysop3.pas:L843-1196` **`statususr`** (2 hits) — `ABCDEFGHIJKLMNOPQRSTUVWXYZ`; `" not found.`

### `OVL13` (overlay, 16,025 B) → suggested `SYSOP7`
- `imp71:IMPULSE__imp71src/SYSOP7.PAS:L214-474` **`sfl`** (7 hits) — `Delete menu file`; `Insert menu file`
- `illus3:ill-main/FILEPED.PAS:L214-477` **`sfl`** (7 hits) — `Delete menu file`; `Insert menu file`
- `tg25:SYSOP7.PAS:L262-522` **`sfl`** (6 hits) — `Delete menu file`; `Insert menu file`
- `tg25:SYSOP9.PAS:L197-435` **`dlbem`** (5 hits) — `" does not exist.`; `]Forward entry`
- `imp71:IMPULSE__imp71src/SYSOP9.PAS:L191-407` **`dlbem`** (5 hits) — `" does not exist.`; `]Forward entry`
- `reneg119:SYSOP7M.PAS:L352-484` **`PositionCommand`** (3 hits) — `Position command`; `Delete command`

### `OVL15` (overlay, 6,944 B) → suggested `MISCX`
- `tg25:MISCX.PAS:L163-320` **`logon1st`** (6 hits) — `Percent of activity..:`; `Critical Errors......:`
- `imp71:IMPULSE__imp71src/MISC5.PAS:L176-337` **`logon1st`** (4 hits) — `Critical Errors......:`; `New users............:`
- `tg25:MISC2.PAS:L60-91` **`bulletins`** (2 hits) — `bulletin;bullet`; `bulletin;`
- `reneg119:MAINT.PAS:L772-925` **`DailyMaint`** (2 hits) — `SYSOP1.LOG`; `SYSOP.LOG`

### `OVL20` (overlay, 6,383 B) → suggested `OVL20`
- `tg25:INIT.PAS:L1068-1084` **`make_voting_dat`** (2 hits) — `<< No Question >>`; `No Comment`
- `tg25:INIT16D3.PAS:L665-681` **`make_voting_dat`** (2 hits) — `<< No Question >>`; `No Comment`
- `tg25:INIT16E1.PAS:L771-787` **`make_voting_dat`** (2 hits) — `<< No Question >>`; `No Comment`
- `tg25:SYSOP10.PAS:L22-83` **`initvotes`** (2 hits) — `<< No Question >>`; `No Comment`

### `OVL21` (overlay, 8,370 B) → suggested `SYSOP1`
- `tg25:SYSOP1.PAS:L395-456` **`nar`** (3 hits) — `Modify protocol`; `Insert protocol`
- `reneg119:SYSOP1.PAS:L764-827` **`ListProtocols`** (3 hits) — `Modify protocol`; `Insert protocol`
- `imp71:IMPULSE__imp71src/SYSOP1.PAS:L381-441` **`nar`** (3 hits) — `Modify protocol`; `Insert protocol`
- `reneg119:RGLNG.PAS:L48-303` **`CompileLanguageStrings`** (2 hits) — `DOWNLOAD`; `UPLOAD`

### `OVL24` (overlay, 6,657 B) → suggested `SYSOP6`
- `tg25:SYSOP6.PAS:L230-303` **`eep`** (3 hits) — `Delete event`; `Modify event`
- `reneg119:SYSOP6.PAS:L911-997` **`ListEvents`** (3 hits) — `Delete event`; `Modify event`
- `imp71:IMPULSE__imp71src/SYSOP6.PAS:L230-303` **`eep`** (3 hits) — `Delete event`; `Modify event`
- `illus3:ill-main/Sysop6.pas:L248-320` **`eep`** (3 hits) — `Delete event`; `Modify event`

### `OVL26` (overlay, 6,127 B) → suggested `SYSOP2K`
- `reneg119:SYSOP2K.PAS:L279-359` **`ModifyArchive`** (3 hits) — `Delete archive`; `Modify archive`
- `illus3:ill-main/Sysop2k.pas:L46-208` **`poarcconfig`** (3 hits) — `Delete archive`; `Modify archive`
- `tg25:SYSOP2FA.PAS:L41-203` **`poarcconfig`** (2 hits) — `Delete archive`; `Insert archive`

### `OVL27` (overlay, 52,963 B) → suggested `OVL27`
- `tg25:SYSOP2A.PAS:L54-81` **`newmodemstring`** (2 hits) — `"~" for a half-second delay`; `"|" for a carriage return`
- `imp71:IMPULSE__imp71src/SYSOP2.PAS:L28-132` **`DrawFirst`** (2 hits) — `File System Configuration`; `Modem Configuration`
- `tg25:SYSOP2G.PAS:L113-194` **`ponewauto`** (2 hits) — `ABCDEFGHIJKLMNOPQRSTUVWXYZ`; `QABCDEFGHI`
- `imp71:IMPULSE__imp71src/SYSOP2G.PAS:L103-186` **`ponewauto`** (2 hits) — `ABCDEFGHIJKLMNOPQRSTUVWXYZ`; `QABCDEFGHI`
- `tg25:SYSOP3.PAS:L788-1129` **`lcmds3`** (2 hits) — `ABCDEFGHIJKLMNOPQRSTUVWXYZ`; `Address`
- `imp71:IMPULSE__imp71src/SYSOP3.PAS:L921-1281` **`lcmds3`** (2 hits) — `ABCDEFGHIJKLMNOPQRSTUVWXYZ`; `Address`

### `OVL28` (overlay, 19,640 B) → suggested `SYSOP8`
- `tg25:SYSOP8.PAS:L285-598` **`bem`** (6 hits) — `Yes, anonymous allowed, selectively`; `No, anonymous not allowed`
- `imp71:IMPULSE__imp71src/SYSOP8.PAS:L277-601` **`bem`** (6 hits) — `Yes, anonymous allowed, selectively`; `No, anonymous not allowed`
- `reneg119:SYSOP8.PAS:L313-685` **`EditMessageArea`** (3 hits) — `Dear Abby`; `Any Name`
- `reneg119:SYSOP8.PAS:L120-130` **`AnonTypeStr`** (3 hits) — `Dear Abby`; `Any Name`
- `imp71:IMPULSE__imp71src/MAIL9.PAS:L211-240` **`mbasestats`** (2 hits) — `Dear Abby`; `Any Name`

### `OVL29` (overlay, 3,927 B) → suggested `INITP`
- `illus3:ill-main/INITP.PAS:L266-907` **`switch`** (3 hits) — `ARCHIVE`; `CONNECT`
- `reneg119:RGLNG.PAS:L48-303` **`CompileLanguageStrings`** (2 hits) — `DOWNLOAD`; `UPLOAD`
- `illus3:ill-main/ILLUSION.PAS:L149-374` **`MenuExec`** (2 hits) — `ARCHIVE`; `UPLOAD`

### `OVL33` (overlay, 26,320 B) → suggested `SYSOP3`
- `tg25:SYSOP3.PAS:L788-1129` **`lcmds3`** (3 hits) — `ABCDEFGHIJKLMNOPQRSTUVWXYZ`; `$Password`
- `imp71:IMPULSE__imp71src/SYSOP3.PAS:L921-1281` **`lcmds3`** (3 hits) — `ABCDEFGHIJKLMNOPQRSTUVWXYZ`; `$Password`
- `tg25:SYSOP3.PAS:L432-586` **`get_f_ac`** (2 hits) — `ABCDEFGHIJKLMNOPQRSTUVWXYZ`; `Deleted`
- `imp71:IMPULSE__imp71src/SYSOP3.PAS:L593-748` **`get_f_ac`** (2 hits) — `ABCDEFGHIJKLMNOPQRSTUVWXYZ`; `Deleted`
- `tg25:SYSOP3.PAS:L83-139` **`shi1`** (3 hits) — `Sex/Age :`; `Deleted`

### `OVL40` (overlay, 23,853 B) → suggested `FILE1`
- `tg25:FILE12.PAS:L134-489` **`plural`** (2 hits) — `files,`; `points`
- `illus3:ill-main/Mfile12.pas:L149-488` **`plural`** (2 hits) — `files,`; `points`
- `illus3:ill-main/NEWFILE.PAS:L804-1143` **`plural`** (2 hits) — `files,`; `points`

### `OVL41` (overlay, 10,539 B) → suggested `OVL41`
- `tg25:SYSOP11.PAS:L106-129` **`showlogs`** (2 hits) — `*> Viewed SysOp Log -`; `sysop.log`

### `OVL43` (overlay, 16,578 B) → suggested `MISC1`
- `tg25:MISC1.PAS:L27-111` **`reqchat`** (3 hits) — `Tried chatting more than`; `nosysop`
- `imp71:IMPULSE__imp71src/MISC1.PAS:L35-64` **`reqchat`** (2 hits) — `Tried chatting more than`; `goaway`
- `illus3:ill-main/Sysop10.pas:L26-80` **`voteprint`** (2 hits) — `Votes as of`; `VOTES.TXT`

### `OVL44` (overlay, 5,192 B) → suggested `MKMSGJAM`
- `illus3:ill-main/Mkmsgjam.pas:L839-1001` **`JamMsgObj`** (3 hits) — `SEEN-BY:`; `MSGID:`

### `OVL46` (overlay, 9,879 B) → suggested `DOORS`
- `tg25:DOORS.PAS:L318-390` **`dodoorfunc`** (3 hits) — `(An MString of "" will shell to DOS `; `This command is inoperative!`
- `illus3:ill-main/DOORS.PAS:L412-496` **`dodoorfunc`** (3 hits) — `(An MString of "" will shell to DOS `; `This command is inoperative!`
- `imp71:IMPULSE__imp71src/DOORS.PAS:L251-321` **`dodoorfunc`** (2 hits) — `This command is inoperative!`; `Now running "`

### `OVL56` (overlay, 17,333 B) → suggested `LOGON`
- `reneg119:LOGON.PAS:L82-241` **`NextItem`** (3 hits) — `**EMSI_ICI`; `EMSI_ISI`
