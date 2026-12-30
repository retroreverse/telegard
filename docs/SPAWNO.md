# SPAWNO in Telegard 3.01

Telegard uses the SPAWNO routines by Ralf Brown to minimize memory use while
shelling to DOS and running other programs. The [original SPAWNO distribution](../vendor/SPWNO413.ZIP)
is the author's `spwno413.zip` archive. Its Pascal object still identifies itself
as SPAWNO v4.12. The source tree uses the distribution's unmodified `SPAWNO.PAS`
and `SPAWNTP.OBJ`. The archive includes documentation, license terms, and
partial library source. [Author’s public archive](https://www.cs.cmu.edu/~ralf/pub-files/)

| File | SHA-256 |
| --- | --- |
| `SPWNO413.ZIP` | `665d00d2cc82bf63e85c650069c1df7ae1aa2859b91b8cd8cce242f1de2b174f` |
| `SPAWNTP.OBJ` | `499ca953aaf368353788c1475926b161ee7b69b05b8116e852423320e979649f` |

The object’s OMF `CODE` segment is 4,635 bytes. Compared with the release load
module at `110Ch:0000h`, its 4,007 non-fixup bytes are identical. The release
has five trailing alignment bytes. The OMF public entries locate `Init_Spawno`
at `1129h` and `Spawn` at `11CEh`. Comparing two compiler layouts with the
release ties the fixup at `089Ah` to the object’s `spawno_error` word at
`DS:D50C`. This also confirms the error word referenced by `DOORS`.

The stock two-pass matcher verifies all 4,635 bytes across both SPAWNO entries,
including the pre-entry assembly body. `DOORS` also passes all 11 routines and
9,879 bytes with the recovered library linked. The fresh project gate passed
48 units with 466 of 467 routines matched. The outstanding routine is an
`ARCVIEW` stub. Its mutation self-check detected an altered opcode.

The reconstructed declaration of `dsD4DE` still overlaps this error word in the
DGROUP registry. The SPAWNO fixup confirms the word address. The original
bounds of `dsD4DE` remain open.
