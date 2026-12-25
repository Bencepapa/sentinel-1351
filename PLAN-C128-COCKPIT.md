# C128 port: status, and how the original's fight works

The native C128 cockpit (`c128-gui/cockpit/cockpit.asm`), joined with the map in
`c128-game`, grows feature by feature until it plays like the original. Each feature
is ported from the C64 code and checked against it.

## Status

Updated 2026-12-25. **Version 2.0, first part** (branch `v2-work`; not tried in VICE yet):

- **Thrust (W, #25)**, from the original's `$FEA7` / `$C81E`, its calls a frame measured with DMA:
  2.6 while it gets faster, 1.75 at full speed, 2 while it slows down. `js/test/v2.js` holds the key for
  100 frames in both games: full speed after 23 frames (C64 21), 1,951 energy (1,871).
- **Red fighters after a jump** (`briefs/v10-test-notes.md` 1): a warp-in under way when a jump started
  went on in hyperspace and ended as three fighters in the meteors' red. A jump now stops it (`V2JUMP`).
- **White points left on the radar** (note 2): an explosion cut off by opening the map left its points on
  the cockpit's art. It is now erased first (`V2EXSTOP`).
- **The PRG is packed** (`c128-game/boot.asm`): 48,897 bytes instead of 58,113, about 9 KB free for more
  packed data (the cover). Boot takes about 1.4 s.
- **The second display** (#7, #1): the star cluster, the ship's systems, the HUD's numbers and the message
  row on the 80-column screen, always current; the key list during the title.
- **Gray stars** (#6), as fixed colours, and **the sun and the planet** in the 3D view (#5) until a fight
  begins; steering turns them out of the view and round. Key E: the original look and back.
- **Heights on the radar** (#4): each ship's H on a stem, up or down from our plane.

See "Version 2.0" in [`c128-game/README.md`](c128-game/README.md).

Updated 2026-11-19. **Title, difficulty selector and first briefing (issue #24).**
Cold boot, F7 restart and both endings return to TITLE. The port uses the C64
cockpit font for the wordmark and credits, moves the two credit colour bands
in opposite directions, and clips the editable scroller to 38 columns. The
scroller accepts letters, digits, spaces and ten punctuation glyphs.
The original three-voice SID tune (the same 13,150 writes at the same frames as
the C64) plays once and stops on F5, F7 or Fire; the selector starts the original's
engine hum. Confirm fires the phasor and cycles the selected label for 155 PAL
frames while the original's welcome ribbon scrolls (white/black ink, a beep every 12
frames, the hum every 6); the original Starfleet briefing (231 glyphs, the original
bar, typing, flash and closing sounds, stars and guns kept in the view) follows. The
resident handoff opens the sector map on completion or a fresh Fire or Space press.
The title package is 3,320 bytes (S1 158 free, 8 under its 13 decode pages); its seven
streams use two newly staged holes (the dead EXIT and START-save bytes) and 40
bytes remain in the START hole; 57 resident bytes remain (the intro's IRQ handlers repeat the title loop's HUD border sequence). The VIC raster IRQ
the C128 KERNAL arms is switched off at TITLEBOOT (it made OVSTART refuse the
TITLE load in VICE). [Overlay layout and checks](briefs/memory-overlay-plan.md#11-title-overlay-and-difficulty-selector)

Updated 2026-11-18. **TIME clock ported**. The JS C64 trace found one call to
`$FAD7` from the raster IRQ at `$0BF6` per active frame. `$FAE9` advances the
clock every 60 ticks and `$FB36` blinks the colon every 30. The C128 matches
both rates in its gameplay frame hook.
`CLOCKTICK` updates the HUD cells at `$484A-$484E` in the top border and freezes
when `ENDMODE` is set. `CLOCKINIT` runs on cold start and game-over reset.
The itch page reads the HUD digits and completed hours at the ending statistics
hook for its victory bonus. The DMA checks in `js/test/itch.js` compare the C64
and C128 frame counts, exercise the hour wrap, and check the clock through
both endings and the restart.

Updated 2026-11-17 (working tree; not committed). **No return to BASIC** (the user's
decision, after RUN/STOP's exit hung in VICE): RUN/STOP does nothing, the exit and
everything that only kept BASIC's state for it are gone (`ENDRESTORE`, the bank-1
copies of `$0200-$1BFF` and the stub page, the PCR/vector save, the cockpit's EXIT and
START's saves); see "No return to BASIC" at the end and `briefs/memory-overlay-plan.md`
section 10 for the free-byte table. **Memory, plan steps 2-4 done**
(`briefs/memory-overlay-plan.md` section 9): bank 1 is the store (reset
snapshot, payload, packages; no VDC RAM written), the overlay slot S1 (`$E960-$F6F8`) holds MINES
in play and the ENDING package from a death/victory to the reset, the ending's resident
core is `$0200-$0556`. The clock uses `$0557-$05CC` (111 code bytes and
7 data bytes), leaving **1,683 bytes free at `$05CD-$0C5F`** in every mode
(plus 6 at `$1A0A`, 8 at `$1BF8`, 109 at `$1C93`, 96 at `$1F79`, 69 at `$1D14`,
248 of zero page). Everything below is built into
`c128-game/sentinel-c128-game.prg` and the browser page (`js/dist/sentinel.html`),
and `node js/test/run.js` ends with "all checks passed".

The minefield is now implemented in `c128-game/mines.asm`, using the resident
area freed by the low-RAM rearrangement. Mines, phasor interception, damage,
the horizontal star birth band and the alignment steering lock are integrated
before the rings. Pitch is ignored; cursor Y is 135..165 (centre 145), entry text owns its
row while flashing, and steering stays locked through the base sequence.
The birth band stays through the visible rings. The original lock is exact 00/00 in front, without a depth threshold.
See "Minefield before the rings" below for original findings,
scheduling differences and the decision about frozen sprites.

Victory (2026-11-17) is now the original's single screen with the HUD and
cockpit kept: view wipe, energy refill, the original text block with the port's
statistics, rank and class, then fire or the original timeout; see "Original
victory screen" below. Current margins: **2 high bytes**, **91 packed bytes**,
**1 glue byte**, **0 ending-workspace bytes** (8 before issues #18-#21), **3 loader bytes**, and
**256 VDC bytes** (the display masters, reports and victory text are a packed
VDC payload staged at `$EA60-$F25F`; the PRG now ends at `$F25F`). Earlier
margins (2026-11-11) were 32 workspace / 0 loader / 13 VDC. The minefield/tunnel occupies `$EA16-$F6F6`, including
398 bytes of packed art. Its 768-byte sprite backup borrows `$8100-$83FF`;
the compressed movement master restores those bytes before flight resumes.
Low code stays `$0C60-$19F8`, plus 17 bytes at `$19F9-$1A09` (issue #20); its
3,206-byte archive is staged at `$D060-$DCE5`, the tunnel stream at `$DCE6-$DEFE`. The ending staging extends the PRG to `$F25F`.
All 2,206 pre-existing lower symbols remain fixed. No commit or push.
VDC follow-up: blank the hardware at START after banking out BASIC ROM and
before settling/snapshot writes;
black foreground/background with attributes and cursor disabled hides the VDC
backup RAM throughout init, play, endings and restart. Helper padding now has
9 bytes left (`$52F7-$52FF`, after issues #18/#19); the ending workspace 0. Dirty-boot,
BASIC ROM mapping and blink-phase regressions live in `js/test/game-end.js`.


Done: the cockpit and its raster schedule, the phasor shot, fighters of all three
squadron types, steering, hits and explosions, enemy fire and the ship being hit,
the approach with the long range scanner, the tracking computer, the message row,
the voice 1 sweeps, the map in the 3D view, a squadron coming into the ship's
sector, hyperspace (path, streaks, energy, countdown, meteors, dodging, the
deflector, the hyperspace cursor), the proton torpedo, the mothership sequences
(the approach, destroying a base with a proton, the friendly base's tractor beam
and repair, the automatic map afterwards and the base sector's re-entry lock),
the enemy base's incoming proton (animation, launch restarts, five hits and return),
the map's battle messages on the cockpit's message line, and the base's preliminary
positioning on the long range scanner before its rings, plus the minefield and star band, and death/planet-loss/victory endings with ratings and restart.

Left, in a suggested order (each with what is already known):

1. **Hyperspace**: the abort (Crsr) and a destroyed hyperspace coordinator.
2. **What the other destroyed systems disable**, and their messages. So far the
   scanners, the sequencer and the tracking computer act on their counters.
3. **Fighters warping in** when lingering in an empty sector (the manual; `$F96B`).
4. ~~Thrust~~ (W, `$FEA7`): done, `c128-game/v2.asm`.
5. Small: opening and closing the map during an unfinished approach restarts it;
   the destruction uses two particle bursts where the original has four; a
   friendly kill also sets the map's DEAD flag (the original `$8E42` only clears
   the cell; check what the original's SURROUND then does on that empty cell).
6. The C64 patch: the hyperspace cursor (about 90-190 bytes; no room in the
    1351 patch yet).

## Handing the work on (for another agent)

- **No return to BASIC** (2026-11-17): RUN/STOP does nothing; BASIC's memory (zero page
  but `$FB-$FE` and the rating's `$2B/$2C`, `$0200-$1BFF`, bank 1 incl. its string area) is the game's and nothing
  of it is saved. Do not add an exit back. The game-over reset (`ENDRESET`) is the only
  restart path.
- Bank 1 and overlays (2026-11-17): bank 1 holds the
  reset snapshot, the payload and the packages (MINES, ENDING); the copy stub is at
  `$0100-$0154` (common RAM), the overlay manager at `$1A10-$1BF7`. Any new reference
  from resident code into S1 (`$E960-$F6F8`) must go through a trampoline (`build.py`
  `audit_s1` fails otherwise); the reset snapshot leaves S1 out. Old browser saves need
  `js/test/old-state.js` (bank 1, stub, ending core of this build) in tests.
  Read `briefs/memory-overlay-plan.md` section 9 before changing the snapshot, S1 or
  enabling VDC (its RAM is free now; the display stays blanked).
  Entry blanks VDC via registers 25/26 before any delay or snapshot write;
  keep this early blanking when changing the entry or reusing VDC RAM.
  The PRG extends to `$F8DE` for init-only staging (ending core, ENDING package, payload, B1INIT, stub, manager).
- TITLE is the third S1 owner. Its compressed streams extend the PRG through
  `$FEF1`. See the overlay plan before placing new load-time data. The title
  and itch tests check real startup. Gameplay fixtures advance through the
  default selector before measuring play and can seed the MINES init image.

- Read first: `README.md`, `c128-game/README.md`, this file, `MAP-LOGIC.md`,
  `FINDINGS.md`, `SHIP-STATUS.md`. The task briefs in `briefs/` show the expected
  form of a task (goal, how to read the original, constraints, tests, handover).
- Build: `python c128-map/build.py`, `python c128-game/build.py` (prints the memory
  left), `python js/build.py`, `python js/bundle.py`. Test: `node js/test/run.js`
  (several minutes; must end with "all checks passed").
- Reading the original: boot `c64game` in Node as `js/test/run.js` does; call
  routines directly with chosen inputs; `m.dma = true` for any timing (without it
  every rate is too fast); `m.vicLog` / `m.sidLog` per frame; `m.setBreak`,
  `m.wpAt`, `m.setKey(row, col, down)`, `m.mouse`; `SentinelDisasm.one(peek, pc)`.
  The original's loops count passes, not frames: measure in frames with DMA.
  The browser page can export a save state (JSON); `m.loadState(m.stateFromText(...))`
  loads one in Node, which is the fastest way to reproduce what the user sees.
- **Do not move code** in the glue (`$5300`), the cockpit's chunks or the map: a
  shift of a few bytes moves page crossings and breaks the fight's split timing.
  Compare symbol addresses outside `$E000` before and after (only same-size
  patches in `build.py` there). New code goes in the `$E000` chunk, reached
  through self-modifying JSR / BIT / JMP slots (`sprcj`, `shpj`, `torpj`, `vv2` /
  `g_vs2`, `VBWORK`), with zero cost in flight and fights when idle.
- Heavy work runs in pieces with raster checks (`TLATE`, `MSSTEP`, `MSVB`,
  `MRARTSTEP`). Tests count late split writes (`$D020` / `$D021` at lines 50-76 /
  230-245, cycles 16-55) and `OVRUN`; both must stay 0. A blanked screen must keep
  the bad lines: use an invalid VIC mode (`$D011 = $7B`, ECM+BMM, black), not
  DEN=0, which removes the line-75 bad line the top split is timed by.
- **Current memory:** see `c128-game/README.md` for the margins.
  `$05CD-$0C5F` has 1,683 bytes free. The minefield (MINES, in S1) uses `$EA16-$F6F6`.
  See the complete lifetime map in `c128-game/README.md`. The minefield is included from `mines.asm` before GINIT3END; append new high code
  before GINIT3END, use the existing hooks, and keep MINEEND/TORPA at `$F6F9`.
  The 3,481-byte mothership/message/repair block now lives at `$0C60-$19F8`.
  Do not shift it: relocation by `$DD00` preserved every page crossing.
  No runtime overlays/unpacks were introduced. TORPA remains 1,927 bytes,
  ending exactly at TSHOT `$FE80`; decoded art is unchanged.
  Init loads packed high code from `$5E00`, STR2Y from `$D000-$D051`, the
  entire low block from `$D100-$DD72`, and runtime tables from `$DF00-$DF8D`.
  B1INIT installs the stub, the PCRs, bank 1's vectors, the manager, the ENDING
  package and the payload before GINIT2; nothing of BASIC's `$0200-$1BFF` is saved
  (no return to BASIC; the old `$6000` temp and `$D200` backup are gone, `$D200-$DFFF`
  is free beneath I/O after init). GINIT2 restores sprite slots and clears the view.
  Init alone selects MMU `$3F`; gameplay stays `$3E` (PCRA `$3E`, PCRB `$7F` for the
  stub), with no KERNAL calls.
  Init uses 2 MHz and returns at 1 MHz. GUNPACK's 142-byte reclamation remains
  unchanged; UPEND, GSEED and GUNPK2 stay intact. The first 74 retired MSUNPACK bytes hold the ending event hooks; all
  following labels retain their offsets. GUNPK2 still calls GINIT3.
  All 2,206 pre-existing symbols below `$E000` are frozen in
  `c128-game/fixed-symbols.json` and checked by build and tests.
  The PRG now ends at `$F25F`, inside the C128 KERNAL LOAD range (below `$FF00`).
  Never stage anything at `$FF05-$FFF9`: the KERNAL does not load it. Keep all
  build bounds, including staging overlaps, backup/copy sizes and reclaimed decoder size.
- Assembler (`mouse/tools/asm.py`): no `label+n` for forward labels, no long
  branches (use JMP), labels are global (prefix them: `g_xx`, `mt_`, `mr`).
- Workflow with the user: they test every build in VICE x128 (and the C64
  original for reference) and want behaviour faithful to the original; commit and
  push only when they ask.

## How the work goes now

The `.asm` files stay the source; the browser runs the PRG that `build.py`
assembles, unchanged. So "updating the JS version" and "updating the PRG" are the
same step: edit `cockpit.asm`, run `python js/build.py` (or commit, and the
pre-commit hook does it), reload the page.

For each feature:

1. **Find it in the original** with the JS workbench on the C64 game: write
   watches (`w ADDR`) on what changes on screen, breakpoints on the routine,
   `d LABEL` to read it. Add the labels to `js/c64-symbols.txt`.
2. **Record what the original does** by calling its routines directly in the
   headless C64 machine with chosen inputs (no need to play to the right moment):
   the phasor test in `js/test/run.js` is the pattern.
3. **Port it** to `cockpit.asm`, routine for routine, keeping the original's
   addresses in comments.
4. **Compare** the port and the original in the same test, frame by frame, and
   check the timing (the cockpit's raster schedule leaves the vertical blank for
   input and stars, and lines 78-194 free while the 3D view is drawn).
5. **Look at it** in the page, and in VICE / on real hardware when timing matters
   (the JS machine steals cycles for bad lines and sprites only with `m.dma`).

## Done

### Phasor shot

Original `$1424` (per frame, in the IRQ), `$1467` (launch, from the main loop),
`$1526` (one of 48 sub-ticks per frame), line routine `$3580`, sound `$15C7` /
`$15E0`, energy `$F8B2`.

- Holding fire arms a shot; the next pass launches it from a gun: the left gun
  when the crosshair is right of the middle, the right gun otherwise (they cross).
  The aim point moves 2 pixels every other shot (`$1417`).
- The path is a line from the gun to the crosshair (x stored halved, bit 7 = sprite
  x bit 8). The shot (sprite 1, multicolor, shapes `$70` down to `$67`) walks along
  it: a step every few sub-ticks, the gap growing by one each step (it slows as it
  recedes), a smaller shape every third step, 1 or 3 points per step from a
  fraction scaled by the path length.
- Pressing fire sets a flag (`$D0`, written only on a press by the input code
  `$02CB-$02D6`, cleared at the end of the shot `$158E`), so one press fires a whole
  shot and holding fire fires the next one as soon as the first is gone. (A first
  version of the port and its test cleared the flag on release, which froze the
  shot in mid-air; found by the user.)
- Yellow at launch, cyan after: the original's colour lookup reads a byte of its
  own code (`LDX $1520` / `LDA $1520,X` = `$1527` = `$13`).
- The gun that fired is red while the shot flies (`$1241`); a shot costs 10
  energy on the HUD; shots are counted (`$F43B`, used in the rating).
- The last 10 points of the path are the hit test window (`$3370`, `$1616`); the
  test itself (`$B7BA`) compares the shot with the enemy sprites.

Port differences: the path is made 24 points per frame instead of all at once
(the original's main loop can spend a whole frame on it, the cockpit's polled
loop cannot); the phasor work runs between lines 78 and 194. The test compares
five shots frame by frame with the original (path, shape, position, colour,
position on the path): identical.

### Type-1 fighters, step (a) of the dogfight

A type-1 wave starts with the cockpit (`NEWWAVE` / `WAVEINIT`, original
`$FF1B`): three twin-pod fighters fly their movement streams (`MOVEN`, original
`$2F6D` / `$2FB9` / `$3005`, one step per frame), drift back toward the middle
of the view every other frame (`EDRIFT`, `$33B6`) and become sprites 4-6 every
4th frame (`PLACE`, `$2E36` / `$2E86`), shaped by depth (`$20-$2F`), yellow,
light green and white. `js/test/run.js` starts the same wave in the original and
in the port and runs both for 2000 frames: positions, sprites shown, shapes, x
and y are identical in every frame.

Port notes: the fight code and the streams live at `$8000-$8FFF` (bank 0 RAM
under the BASIC ROM, visible with MMU `$0E`); the fighter and shot shapes sit in
bitmap rows 0-2 and 23-24 (`$6000-$63BF`, `$7CC0-$7FFF`), which are behind the
HUD and bottom text strips and never shown as bitmap, so the VIC can use them as
26 more sprite slots; the fight runs between the gun split (line 194) and line
230, because the star field already fills the vertical blank (up to 113 of 126
lines). In the original the carry going into the drift's comparisons comes from
unrelated code; the test sets it, so in play a drift step can differ by one unit.

### Steering, hits and explosions, steps (b) and (c)

- **Steering** (`STEER`, original `$39C1`): translated instruction for
  instruction from the disassembly (every line keeps its address as a comment).
  The joystick byte (with the mouse patch's mask: the crosshair off centre steers)
  rotates every fighter around the ship. The test runs the original and the port
  with a scripted joystick for 2000 frames: identical. Steering takes up to 18
  lines a frame; it runs in the vertical blank at 2 MHz (see below).
- **Hit test** (`SHOTHIT` / `HITBOX`, `$3244` / `$324C` / `$3371`), once a frame:
  in the last 10 points of its path the shot hits a fighter shown within 12
  pixels across and 10 down. A fighter takes `ETYPE` shots (`EHITS`, `$C59A`); a
  hit that does not destroy it ends the shot. A kill: the fighter is gone, the
  shot disappears, TARGETS on the HUD counts down (`$3CC4`), kills are counted.
  The test fires at fighters in both programs (kills, a two-shot fighter, misses):
  identical.
- **Hit sound and flash** (`HITSND` `$3349`, `FLASH` `$1321`, `HITSND2` `$C3A8`):
  voice 2 noise, and the 3D view's background and border go light blue, blue,
  light blue, white, blue, black (6 frames each).
- **Explosion** (`EXPLODE` / `EXPTICK` / `PSTEP`, `$16B3`): 26 white points (the
  first 12 two pixels tall) fly apart from the fighter's place, drifting with its
  last step, in 20 steps that come faster; plotted only into empty pixels and
  erased only where still white. The test runs 3 explosions in both on the same
  bitmap: points and bitmap identical at every step. The original counts main
  loop passes between steps (about 8 a frame in a fight), the port counts 8 a
  frame; a step (up to 76 pixels) is spread over the free time of the 3D view
  and the fight slot, with a raster check per point.

Found in the original: a kill with the fighter's sprite above y 60 (or at 240
and below) jumps from `$3320` to `$3337` with a byte still on the stack, so the
interrupt's RTS goes astray (a crash, presumably rare in play); the port pulls
the byte. The explosion's points can reach bitmap rows 0-2, which in the port
hold sprite shapes, so the port does not plot there (hidden behind the HUD
anyway).

### Enemy fire and the ship being hit, step (d)

- **Enemy fire** (`EFRAME` / `EFIRE`, `$C947`): the fighters take turns; when the
  delay runs out (by difficulty) the one whose turn it is fires if it is shown at
  x `$44-$FF`, y `$6C-$B3`. The shot is sprite 2, single colour, doubled, its
  colour cycling, shapes `$67` up to `$70`, moving away from the middle of the
  view; at `$70` it reaches the ship. The original calls `$C947` once per main
  loop pass; the port calls it 13 times a frame (see Speeds).
- **The ship hit** (`SHIPHIT`, `$84D7` / `$85D9`, the map program's model): a
  random working system loses a point, the shields one point (HUD), below 0 the
  ship is lost (`SHIPLOST`; the game-over sequence is not ported, the cockpit goes
  on). Difficulty `DIFF` (0-4, default 0) sets systems, shields and the fire rate.
  The destroyed-system messages are not shown yet.
- **Flash** (`$1321` with `$1303`): white, light red, orange, white, red, black.
- **The second explosion** (`EXPLODE2`, `$9DAA`): 12 points, all two pixels tall,
  where the shot reached the ship; generated from the first.
- The test runs enemy fire in the original and the port at difficulties 1 and 3
  for 3000 frames each (16 calls a frame): shots, positions, shapes, steps, the
  explosion's start and its points are identical. Quirks kept: the steps worked out
  from the fighter's stream at launch are dropped (`$CA13`); the step test reads
  zero page `$04` instead of `#$04` (`$CB6C`); the second explosion never checks
  its y at the start.

**2 MHz in the border.** The frame was full (star field 113 of 126 vertical blank
lines, the fight slot 194-230 nearly full). The cockpit now switches to 2 MHz
(`$D030` bit 0) from line 251 to line 47, where the VIC-IIe fetches nothing
(sprites off, no bad lines): the star field, steering, enemy fire and explosion
work run there at twice the speed. The JS machine's raster timing follows `$D030`
(it used to scale the whole frame). Steering now runs there whole, after the star
field (one step before the movers instead of after them). In 6000 frames of aimed
play no slot runs late and no frame overruns.

## One program, the approach, the scanners

`c128-game/` joins the cockpit and the map (see its README): the map opens in the 3D
view with the fight going on behind it, fire on another sector jumps there at once,
the world's clock runs all the time, the sector's squadron comes in groups, TARGETS and
the kills follow the map's COUNT. The cockpit picture's master copies are at
`$5000-$5FDF` (bank 0 RAM the VIC-IIe cannot use).

### The approach phase and the long range scanner

**Ported** (cockpit and c128-game): arrival (`ARRIVE`), the groups' layout
(`LAYOUT` / `LYPLACE`, `$3D58` / `$3DA6`), the long range scanner's row with its
readings and blip (`LRSCAN`, `APINIT`, `BLIPPOS`, `$3776` / `$3736` / `$38E8`), fire
choosing a group, closing in (`CLOSEIN`, `$C848`), the arrival check and the group
becoming fighters (`ARRCHK`, `GROUPIN`, `$C730` / `$C749`), the next group after a
group is down (`KILL`, `$3D23`), the radar marks in the scanner box in both modes
(`RADAR`, `MARKER`, `$305F` / `$3166` / `$3138`), the number under the crosshair and
its colour (`NUMBER`, `DIST`, `$3935` / `$2C43`), and shooting down the enemy shot
(`HITSHOT`, `$3287`). The test compares distance, readings, radar marks and the
number with the original in 600 random cases; a play test aligns a group, rushes
in and sees it arrive. Per frame the port steers 4 times, drifts twice and rushes
the distance of 16 passes at once; the layout runs a group a frame in the vertical
blank; the approach's work uses the 3D view's time (no phasor then). Not ported:
sprites for groups that come close.
On arrival the original leaves the groups where hyperspace put them; the port lays
them out at once.


What happens on arrival in a squadron's sector (`$FCE1-$FD7A`, `$C6A9`):

- The squadron (`COUNT` ships) is split into **groups of up to 3**
  (`$C593-$C595`, `$3D58`), placed far away; `$E3` = 1 (approaching).
- The approach loop `$C6A9` steers (`$39C1`, every 4 passes), moves, and every
  32 passes checks each group's **distance** (`$2C43`): `|x - $88A0| + |y - $8890|
  + |z - $8690|`, 16 bits. Below `$0400` the group **arrives** (`$C749`): it becomes
  up to 3 fighters around its position (`$FF1B` + offset), the dogfight starts.
- **Fire selects the next group** (`$3801-$382A`, needs the long range scan
  sequencer `$3F`), with a sound (`$38D0`).
- **Closing in** (`$C848`): when the chosen group is in front (`$C847` = 1) and the
  long range scanner's side and up readings are both 0-3, the ship rushes forward:
  12 depth steps of -6 per call (`$C81E`), the speed `$F209` and its sound.
- When all fighters of a group are down, after a pause (`$C8D4`, 15 counts) `$E3`
  goes back to 1: the next group is approached.

**The long range scanner's numbers** (`$382D-$38CF`, text row 23, `$57A1-$57B5`):
three readings for the chosen group, X (side), Y (up) and Z: each from the high
byte of the coordinate minus 8 (`$389C`), a sign glyph (`$6B` / `$6D`), and the
size looked up in a table at `$ED00`, which is linear: 0-127 becomes 0-99
(`n * 99 / 127`), shown as two decimal digits. So each reading is the group's
offset along that axis in 256-unit steps, scaled to 0-99. Side and up both 0-3 = the
group is straight ahead (that is what `$C848` waits for).

**The number under the crosshair** (`$3935`, a sprite with three digits): the
distance (`$2C43`) of the chosen group (approach) or of the first live fighter
(dogfight), high byte / 2, in decimal. **Its colour**: white (`$01`) when the
target is in front (depth at or beyond `$8690`), light green (`$0D`) when it is
behind. 000 when TARGETS is 0.

**Flying from sector to sector without a hyperspace jump**: in the code the
ship's sector (`$92` / `$93`) is written only at the start (`$2100`) and on
hyperspace arrival (`$FCD0-$FCDF`, with the coordinator's random column error).
Thrust (`$FEA7`, `$C81E`) only moves the objects in the sector closer. So far
nothing shows another way; to check in the game: a write watch on `$92` in the
page's debugger while doing it shows which code changes the sector.

## Reference: what the original does

### Enemies

What the code says about the enemies (found with the JS workbench; labels in
`js/c64-symbols.txt`):

| Squadron type | Map colour | Enemy | Shapes | Shots to destroy |
|---|---|---|---|---|
| 1 | light blue (`$1E`) | twin-pod fighter (the small H) | `$20-$2F`, 16 sizes by distance (`$2E86`) | 1 |
| 2 | light green (`$1D`) | spiky ship, multicolor | `$3E-$44` by distance (`$2EBE`, table `$2EAE`) | 2 |
| 3 | purple (`$14`) | lens ship / saucer, multicolor | `$31-$38` by distance (`$2F18`, table `$2F08`) | 3 |

- The squadron type of the fight (`$A5`) picks the shape routine by patching a
  jump (`$2E7B`, targets at `$2E30` / `$2E33`, set at `$C80C` and `$FFAF`).
- Up to **3 enemies at once**, sprites 4-6; a squadron comes in waves
  (`$C593`). Each enemy has a position: x `$16/$17`, y `$1C/$1D`, depth z
  `$22/$23` (16 bit, X = 0, 2, 4); the depth picks the shape size.
- Each enemy's hit counter (`$C59A-$C59C`) starts at the type number
  (`$C7A6`); a hit lowers it (`$32A7`); at 0 the enemy is destroyed (`$32BE`),
  otherwise the shot stops there and the enemy's colour steps (`$2EC4`).
- Enemy fire is sprite 2, shapes `$66-$70` growing as it comes in; sprite 3 is
  the right gun; sprite 0 the crosshair, sprite 1 the player's shot.
- Seen in the start sector: three type-1 fighters at once, shields 40 to 24 in
  about two minutes.
- Others: **mines** around the motherships (`$71-$7C`, `$CCDF` / `$CD27`), and the
  enemy mothership's proton torpedo (see step 4); both belong to the mothership
  sequences.

#### How a fight runs (traced in the original, with the user's description)

**Phase 1, approach.** Entering a squadron's sector, the three position slots
(x `$16/$17`, y `$1C/$1D`, depth `$22/$23`, X = 0, 2, 4) hold up to three
**groups** of fighters, far away (values like `$06xx-$0Dxx`). The player turns
the ship (`$39C1`, rotation of every slot around the ship, all four directions,
about 700 bytes) to bring the selected group to 0 bearing and 0 pitch on the
long-range scanner; fire switches between groups (user). The ship then closes in
fast (user); the range shows under the crosshair. The loop is `$C6A9-$C746`:
every pass it checks whether a group is close enough (`$2C43`, `$2CDE`).

**Phase 2, the group arrives.** `$C749-$C7C0` turns the group into fighters:
its position becomes an offset (`$2B-$30`), `$FF1B` sets the three fighters'
start positions (x `$888C` / `$8850` / `$88AF`, y `$8880` / `$888C` / `$8864`,
depth `$8B14` / `$8B28` / `$8B00`, i.e. beyond the visible depths) and their
movement streams, the offset is added, and hit counters and alive flags get the
type. They then come in one by one, at most 3 on screen (user).

**Phase 3, the dogfight.** Per main-loop pass (the loop is not tied to the frame:
about 16 passes per frame in the JS machine, a little fewer on a real C64):

| What | Original | How often |
|---|---|---|
| fighters fly their movement streams | `$2F6D`, `$2FB9`, `$3005` (one each) | every 16 passes (about once a frame) |
| steering moves (rotates) them around the ship | `$39C1` | every 4 passes |
| attackers drift back toward the middle of the view (x `$8832-$890E`, y `$885E-$88AE`, depth `$8640-$87E0`, 4 units per call) | `$33B6` | every 32 passes |
| the ship's thrust: held key `$FDE6` speeds up (`$F209`), costs 10 energy per step, brings all slots closer (depth -6 per `$C81E`) | `$FEA7` | every 4 passes |
| automatic tracking computer: while system 4 (`$3D`) works and tracking is on, it steers the ship toward a target fighter; destroyed, it switches off (`$89EB`) and the fighters drift out of view (user) | `$89E6`, `$8B49`, `$8BED` | every 32 passes |
| fighters -> sprites 4-6 (shape by depth, hidden outside x `$8751-$894F`, y high byte `$88`, depth `$86xx-$87xx`) | `$2E36` x3, via the patched jump `$2E7B` | IRQ, every 4th frame |

**Movement streams** (type 1): three tables of signed steps (bit 7 = minus,
`$2BEF` / `$2C0B` / `$2C27` add them): x `$E800`, y `$EA00`, depth `$EB00`, 512
steps each, looping; the three fighters start at offsets `$00`, `$AA`, `$54`.
A fighter takes one step per call for type 1; types 2 and 3 step every 1 and 2
calls (`$2F8B`), so the bigger ships move more slowly. Types 2 and 3 use other
x / y tables (`$FF15`, `$FF18`).

**Frame budget** (measured with `m.dma`, the VIC's stolen cycles): colours change in
the horizontal blank (`WAITST`: a second look at the raster halves the polling's jitter;
line 76's are timed by the bad line 75). In a fight the fighters and the tracking passes run
in the 3D view's free time, or at 2 MHz when a shot's launch used it up (the stars
then wait a frame). 2 MHz runs from line 251 to 47: lines 243-250 show the text row with the lower screws,
so the VIC-IIe needs its accesses there. The squadrons' move and a squadron's
arrival run in the 3D view's time too (`VIEWWORK`).

**Speeds** (the original measured with `m.dma`, which matched what the user saw in
VICE; rates measured without it are too fast): stars 0.44 pixels a frame (0.48 in an
empty sector, 0.38 in a fight), fighters 0.79 stream steps a frame, enemy fire 13 calls a
frame, tracking 5.85 passes a frame, a shot about 25 frames (it charges 7 first).

**Port notes.** The cockpit is frame-locked, the original is not: its rates are
in Speeds above. VIC bank 1 has exactly 16 sprite slots free (`$4C00-$4FFF`; `$5000-$5FFF` shows
the character ROM on the C128), so the shot and the fighters get one slot each,
refilled from shape tables kept elsewhere. Bank 0 RAM `$8000-$BFFF` is free with
the cockpit's MMU setting (`$0E`) for the new code and tables.

The squadrons: twin-pod fighters (shapes `$20-$30`, several rotations), lens
ships (`$31-$38`, multicolor), mines / drones (`$71-$7C`); enemy fire `$66-$70`
is the same shrinking sequence as the player's shot. Known entry points:

- hit test `$B7BA`: reads `$D01E` (sprite-sprite collisions) and the shot's
  position against the enemy sprites' shadow positions `$EB+`, for sprites 2-5,
  during the hit window; on a hit, `$CBFB` / `$CC01` tables, explosion shapes
  `$60-$63`;
- the ship being hit: `$84D7` is called from `$2953`, `$CA7B`, `$CD3B`, `$CF90`
  (enemy fire reaching the player, a ram, ...); `SHIP-STATUS.md` has the damage
  rules, already ported for the map program's ship panel;
- the squadron marker in the bitmap (`$3166`, a small H): ported as the radar's marks
  (`MARKER`).

### Scanners and the tracking computer

- long range scanner (system 1, `$3A`, read at `$30EC`), short range scanner
  (system 2, `$3B`, read at `$30D8`, `$9A5A`), scan sequencer (system 6, `$3F`,
  `$3813`): the rectangle under the view (the "radar" with the circle) shows
  them; **done**;
- automatic tracking computer (system 4, `$3D`, read at `$89EB`, `$8A5A`):
  **done** (`TRKCHK`, `TRKFRAME`/`TPASS`, `TAIM`, `TMOVE`). A (or T) asks for it;
  its own main loop `$8A34` replaces the fight loop: no steering, the view turns
  toward the first live fighter and pulls it into the view, "AUTO TRACKING
  ENGAGED" scrolls in row 23 (the system message scroller `$9BE5`/`$9CD3`/`$13D5`,
  ported as `MSGSCR`/`MSGTICK`/`MSGFRAME`), the crosshair animates. A destroyed
  computer switches it off. See FINDINGS.md for the rates.

Each is disabled when its system counter reaches 0.

### Hyperspace (traced 2026-11-03, JS machine with `m.dma`)

A jump from the map (`$FC9A JSR $B3E0`) runs three loops, `$BA` = 1 throughout:

| Phase | Code | Frames (one jump) | What happens |
|---|---|---|---|
| Plot and accelerate | `$B3F6-$B550` | ~230 | the map stays; the flight path is plotted (`$2B14`); the speed `$F209` falls `$41` to `$03`, so the stars stream; the map is cleared at the end (`$B4D7-$B53A`) |
| Hyperspace | `$B55D-$B6CE` | ~480 (this jump; it depends on the distance) | `$DA`=3, `$E5`=3; the destination's groups are set up (`$3D79`); meteors, deflector, energy, scanner, countdown |
| Decelerate | `$B6CF-$B755` | ~120 | `$F209` back up to `$41`; `$B755-$B78A` restores the cockpit, `$B8`=0 |

In hyperspace, per main-loop pass:

- **Meteors** (`$288F`, 3 calls a pass): up to 7 slots (`$2813` active, `$280C` delay), sprites 1, 2, 4, 5, 6 (via `$98`), shapes from `$66` growing (the enemy-fire shapes), start at x `$7B-$BA`, y `$61-$A0`. A meteor that reaches full size hits the ship (`$84D7`) unless the deflector is on.
- **Dodging** (`$B8D9`, every 16 passes): the joystick moves every meteor away, more for bigger ones, in all four directions (`$96` bits 0-3).
- **Positioning** (`$9A95`, every 2 passes): the joystick moves the destination's slots: left/right x by `$40` (`$2BEF`), up/down depth by `$40` (`$2C27`). So the ship can arrive nearer to a target (the manual's tip for mothership minefields).
- **Deflector** (`$270D`, every 4 passes): fire (`$97`) sets `$FD` = `$0D` (the hit routine `$84D7` does nothing while `$FD` is set), recolours the view (`$BA99` into colour RAM) and plays a tone; while held it costs 15 energy a call (`$F8B2` + 5 x `$F8A1`). Measured: about 300 energy in 30 frames.
- **Energy** (`$F8A1`, every 8 passes): about 1 unit a frame, ten times the normal rate.
- **Length of the jump**: the hyperspace phase counts `$B3DA` down from `$2B13`, the number of points of the flight path that `$2B14` plots on the map (`$3580`, stored at `$2B6D`); a step takes 38 passes (`$B3DB` = `$26`). So a jump to the far corner of the map takes longer. The acceleration phase is fixed (`$3A` steps).
- Stars `$F0B4` at speed `$03` (the long streaks), the scanner's readings and blip (`$3736`, `$3776`), the countdown `$B3DA` drawn in text row 17-20 (`$0813`), the drift `$33B6` and the map's tick `$BE29` every 128 passes, enemy-fire-style explosions `$9DAA` / `$16B3`.
- **Abort**: Crsr (`$FDED`) in the first two phases ends the jump at once (`$B442`, `$B5DD`), random destination column 1-8 and row 1-4 (`$B5E2-$B5F9`).
- **Hyperspace coordinator destroyed** (`$3E`): the destination column is off by up to one (`$FCBD-$FCD0`).

**Sprites in hyperspace:** 1, 2, 4, 5, 6 are meteors, 0 and 3 the guns in the lower split, 7 the barrels; sprite 0 in the upper area (the crosshair) is hidden (y 0). So the crosshair sprite is free for a mouse pointer, in the C64 game and in the port.

**Mouse in hyperspace:** with a mouse, the 1351 patch turns motion into joystick directions (`MSYN`, `$B8` is not 0 in hyperspace), so a direction lasts one frame per movement: meteors move only a little, and there is no feedback. With the crosshair shown at the pointer and its offset from the centre held as a direction (the cockpit's rule, `DS`), steering in hyperspace works like flight.

- **Port:** the crosshair stays on in hyperspace with a mouse; the cockpit's steering mask gives `JOY`.
- **C64 patch:** needs a hook in the hyperspace loop and about 60 more bytes, and the patch has none left. Candidate: sprite shape `$3D` (`$4F40-$4F7F`), a fifth globe frame that the planet's cycle (`$39-$3C`) never shows and no code addresses; to confirm with a fill test in play.

Port order: (1) memory: room for about 2-3 KB (bank 1 or the RAM under the KERNAL, see the Status's note); (2) the hyperspace loop with stars, energy, countdown, deceleration and the arrival (no meteors); (3) meteors, dodging, deflector, hits (done: `HMALL` counts the original's 8.4 calls of `$288F` a frame off at once, `HSPRC` puts the meteors on sprites 1, 2, 4, 5, 6 through a JSR switched at `sprcj`, the shield's lines are drawn while accelerating, `HDEFL` holds voice 1; more code at `$E000`, loaded at `$6400` and moved by GAMEINIT); (4) positioning and the scanner (done: at the jump `HSCANGO` lays the destination's groups out and puts them level, `$B58B-$B5C8`; `HSCANF` positions them, `$9A95`, and reads them out, `$3776`; `HARRIVE` keeps the slots; the radar's mode, the blip and the circles go in the vertical blank); (5) the plotted path and acceleration on the map (done: the path, a 2 x 2 brown point a frame, `$2B14`; the map's lines erased as by `$B0F2` with `$B077` set, brown pixels kept, about 230 frames; the border's pulse, `$09B7`; the engine, `$10DF` / `$1123` on voice 3; the rush, `$094E`, at the jump); (6) abort and a destroyed coordinator; (7) the mouse pointer, then the same in the C64 patch.

### Hyperspace: earlier notes

From the map, fire picks a sector; `$B700` counts the jump (`$B3DA` up to
`$3A`, `$B3DB` every 6), the star field changes, `$B764` returns to the cockpit
and recentres the crosshair, `$FCB8` sets the new sector `$92` / `$93` (off by up
to a column when the hyperspace coordinator, system 5, is destroyed), `$FBFB`
checks what is in the sector (`$FC77` for a mothership). From the manual: Crsr aborts
the jump; W holds the booster; the long range scanner runs, meteoroids come, fire works
the deflector (blue flash and energy, or red and a shield without it). Memory: the map's
code is full up to `$C000`, so the new code goes in the glue (`$5300-$5FFF`), or bank 1.

### Mothership sequences

Implemented in `c128-game/game.asm` (`MSECTOR`, `MSVIEW`, `MSSTEP`, `MSCINIT`,
`MSVB`, `MSPSTEP`, `MSBLAST`, `MSFINISH`, `MSRETURN`). STATE `$80` is enemy,
`$FF` friendly (`MSKIND`, original `$E2=1/0`).

Original findings, checked against the unpacked C64 v10 routines:

- Entry is `$FCE1`, mothership branch `$FD3B`, setting `$E1=1` for either kind.
  Enemy: GORGANITOR BASESTAR DETECTED, downward `$0921` sweep; friendly:
  ENTERING BASE SECTOR, no entry sweep. Both use yellow/orange, ten flips;
  the original's rate 5 is in loop passes: every 20 frames in the measured entry
  (after two quick flips), which the port uses. `$FBFB/$FC77` are map/path dispatch, not the full setup.
- `$8C3F/$8C44` perform preliminary long-range positioning; `$8D1C` reaches
  `$9054`, waits for `$0F7F`, then `$8D56` calls `$909D`. The port still starts
  the ring approach after the closing wipe, without this preliminary phase.
- `$909D` initializes centre `$50,$64`, radius 1. `$90F3` increases radius every
  **128 loop passes, not 128 video frames**. `$3674` grows by 3 for an enemy,
  by 1 for a friend, producing the unusual concentric shapes. Port `MSSTEP`
  matches all 74 friendly/enemy radii pixel for pixel.
- From radius 12, `$8F05` draws the rectangular opening via `$B39A/$EF45` (value
  2, protected by later circles). `$8ED2` patches its width operand `$8F06` to
  **10**, not the unpatched literal 20. With n=radius-12: x=75-ceil(n/2),
  y=100-ceil(n/2), width=10+n, height=1+n, including both endpoints. Nested
  outlines fill the rectangle; `MSCINIT/MSVB` draw an equivalent filled area.
  All 74 cumulative centre/ring stages are compared against the original.

Proton rule and phase (destroying either kind of base):

- `$BB81` tests `$E1`, `$8ED1` and `$953E` at the end of the player's proton
  flight, after clearing `$BACE`. Only a base sector, an opening already
  started (radius >=12), and phase 1 set `$8C3E` and `$BAD1`.
- A miss leaves `$BAD1=0`: the approach continues. This includes shots before
  radius 12 and friendly-base shots in the hidden phase 0. The user confirmed
  repeated misses followed by friendly repair in VICE. `MSBLAST` implements
  this truth table; a miss ends the proton immediately, preserving colour RAM,
  border and background and continuing the approach. Phase/radius are sampled
  on arrival, not launch.
- `$953F` runs every 32 passes, toggling `$953E` after 25 calls. `$8ED2` starts
  the phase randomly and the first period randomly in 1-64 calls. Enemy phase
  0 sets a random `$1x` matrix colour every call; phase 1 uses `$11`. Friendly
  is always `$11`, with the same hidden phase controlling vulnerability.
- `MSPSTEP` schedules four calls per measured radius interval; `MSPCALL` uses
  the original 25-call counter. With DMA, first three toggles with counter 25
  and phase 0 measure **port 37/74/115 frames vs original 36/75/115** in a
  friendly approach. Both initial random values use the map's RNG.
- `MSPAINT` bounds matrix fills in vertical blank (line 256+12 deadline), yielding
  rows across frames. During flicker, an unfinished fill uses the latest colour;
  phase 1 restarts a complete white fill. Centre work takes priority. Heavy jobs
  replace stars in those blanks. The colour effect is therefore a bounded row
  approximation of the original whole-view flicker.

End of the sequence:

- Normal endpoints are **enemy `$22`** (`$917A`), **friendly `$28`** (`$9184`).
  Measured radius-2-to-end growth: port about 230/269 frames, original 234/265.
  Tests measure the original afresh with DMA and allow at most ten frames drift.
- `$9162` returns early only for a successful proton blast. `$8D64` skips beam
  and repair after a kill. `$8F53` waits for the blast, shows BASESTAR DESTROYED
  CAPTAIN (white/black, rate 20, 15 flips), clears the view, and starts four
  bursts. `$9020` erases growing biased rings from 1 to `$2C`, callback `$EEFB`,
  bias +1 per radius. `$8E42` clears the map cell on `$8C3E`.
- Port `MSFINISH` waits for any proton/flash, shows the message, wipes one view
  row per frame, seeds the two existing particle systems (26+12 points), and
  runs the 44 erasing circles through `MSSTEP`. It reuses two bursts rather than
  the original four; the effect is raster-budgeted rather than one blocking loop.
  Tests check every death radius, the erase mode, and unchanged cockpit art.
- `MSRETURN` clears STATE/COUNT and any pending movement-copy cell on a kill,
  marks a friendly base's matching strategic DEAD flag, and opens the map.
  A normal enemy endpoint opens the map immediately; a surviving friend now docks and repairs first (below). Enemy weapons remain absent.
- The existing own-sector `g_mi8` JMP is redirected to RTS while `MSLOCK=1`, so
  fire on the just-completed base sector leaves the map open. Other targets
  still work. `MSECTOR` clears this lock on arrival elsewhere. Manually closing
  the map does not restart a completed base; jumping elsewhere is required.

Friendly beam and repair (`MRSTART` / `MBEAM` / `MRREPAIR`):

- Original `$918E` tests `$E2 | $BACE | $BAD1 | $8C3E` before drawing. The
  port's `MSFINISH` waits out any proton/flash, takes the destruction branch on
  a kill, and dispatches only `$FF` to docking. Enemy endpoints still return
  immediately. A phase-off friendly proton miss continues the approach and
  eventually receives the same repairs.
- `$3580` builds 77 points from (60,110) to (15,186), and (100,110) to
  (146,186); `$91C4` takes the first 76. For point i=0..75 the radius is
  `1+floor((i+4)/10)`; both circles have bias 1 and use `$EF30`: draw pixel
  value 1 only on empty pixels. The paths/rings are white against the blue
  friendly base. Both paths and all 152 cumulative rings are compared with
  the original in tests. The original beam measures 95-97 DMA frames.
- Original repair `$92E3` switches to text and clears rows 3..24. The eight
  names at `$9245` type at columns 0, rows 4,6,8,10,12,14,16,18, green 13:
  PHASOR CANNONS; LONG RANGE SCANNER; SHORT RANGE SCANNER; STELLAR GRID;
  AUTOMATIC TRACKING COMPUTER; HYPERSPACE COORDINATOR; LONG RANGE SCAN
  SEQUENCER; COMMUNICATIONS MODULE. Lengths 14,18,19,12,27,22,25,21;
  158 characters take 62-64 DMA frames. `$9489` beeps for each character.
- `$9436` snapshots whether each system works. `$943F` alternates whole-row
  colour nibbles: `$DD` for working, `$72` for destroyed; roughly every 20
  frames during a damaged scan. `$94AD` writes 11 characters at column 29:
  `OPERATIONAL`, or three spaces plus `REPAIRED`. `$9510` does a random-colour
  scan/noise on the bottom bands for a damaged system; `$223D` confirms each
  result with a pulse beep. Main-loop scans take about 28 frames for a working
  system or 81 with the damaged-system scan. First OPERATIONAL is about 81
  frames after typing; first REPAIRED about 134 frames after typing.
- Energy starts charging after the report is typed (`$93BB` sets `$F86B`),
  **nine units per DMA frame**, BCD HUD 0000..9999; `$FA3C` starts voice 2 at
  `$1200`, triangle `$11`, AD `$05`, SR 0. `$FA33` clears the charging flag at
  9999. There are no separate SHIELD/ENERGY sentences: the existing HUD shows
  those values. Shields and hit points do not rise one by one: at the very end
  `$9430` increments byte `$8450`, then `$8451` restores all difficulty-based
  hit points and shield capacity. The original has no proton clamp: 255 wraps
  to 0, while its two HUD digits show the last two decimal digits.
- VICE follow-up fixes (`briefs/mothership-repair-fixes.md`): the report now
  matches the original addresses: names at `$48A0 + 80*n` (rows **4,6,...18**,
  column 0), results at `$48BD + 80*n` (column 29). These correspond exactly
  to original `$54A0` / `$54BD`; the physical left margin is the normal text
  screen border, not an extra prefix in the strings. The entire lower screen
  is text while reporting: radar, cockpit art, crosshair and guns are hidden.
- No temporary font is copied into live fighter bitmap slots. The report uses
  the original `$4000` font and `$4800` screen (`$D016=$08`, `$D018=$20`). The
  eight-byte raster slot becomes JSR+NOPs while reporting; reducing the line-74
  wait from 10 to 5 iterations compensates its 24 extra cycles (25 saved).
  Every slot and wait immediate is restored afterward, with zero idle cost.
- `$9510` is now visible: solid character `$3F` blocks at columns 12..27,
  rows 20 and 21 (`$4B2C` / `$4B54`), with random colour writes to `$DB2C` /
  `$DB54`. Original `$94F8` makes glyph `$3F` solid by filling `$41F8-$41FF`
  with FF; the port now does that too and restores the saved original glyph.
  The initial scan and each damaged-system scan animate these blocks. DMA
  measurements find 8,704 colour writes per original scan, about 48–53 frames.
  Bounded port jobs use 36 pairs in the view and 52 in the 2 MHz blank, with a
  `TLATE` line-264 start deadline for the latter; late work yields. Damaged-scan
  triangle beeps retain `$9973` settings (voice 1, frequency `$6200`, AD 2,
  SR 0, gate/wave `$11`) and repeat while scanning, alongside red/yellow rows.
- Beam work still yields at view lines 168/174 and blank line 280. Rays now
  continue across the cockpit to the guns. Only y>=184 is excluded: these are
  invisible bitmap rows under the bottom text strip, containing live shot and
  radar sprites. All 152 ring stages are compared against the original through
  y=183, including the cockpit. Clean cockpit art has no pixel value 1 (asserted
  by the build), so removing only 01 pixels restores its exact pre-beam bitmap.
- The report starts black (`$D011 = $7B`, an invalid mode) while the old rows
  are cleared, and only then turns its text on (`MRTEXTON`), so an earlier
  report never shows. The radar's sweep (`RADSTEP`, both `JSR`s at `VBWORK`) is
  off during the report: it paints the radar box's colour RAM, which in text
  mode lies under the computer's blocks.
- Completion first enters state 11. Like the original `$8D7C-$8DB0`, it blanks
  the lower display (the same invalid mode, keeping the split timing) before
  preparing the map; the cockpit art is restored 64 bytes a call; it never exposes the old base in
  the repaired palette. Raster-budgeted jobs clear the view, erase beam-only
  pixels from cockpit art, restore cockpit colour RAM, and restore the block
  glyph. Only then do the original bitmap/input slots return and `MSRETURN`
  open the map with the existing re-entry lock. The lifetime HITS are preserved;
  SYSHP, SHLD/HUDS, energy and proton byte-wrap behavior remain as before.
- **Root cause of the VICE sprite noise:** the first repair build placed report
  text at `$4D80-$4E3B`, which holds all three long-range scanner blip shapes,
  and beam X paths at `$4F40-$4FBF`, which holds both firing-barrel shapes. This
  corrupted the PRG's sprite assets even before docking; a before/after-only
  test missed it. New tests compare these shapes against the original sprite
  asset file as well as comparing every sprite region and all font/shot/fighter
  masters, cockpit art and persistent colour masters before/after docking.
- Generated text now occupies `$2F50-$2FED`, words/lengths `$2CC0-$2CDD`, paths
  `$36D0-$3767`. They are after XHI, after type-1 masters, and after DIGF,
  respectively; **no sprite slots hold repair data**. Small helpers use asserted
  padding gaps at `$28D7`, `$2CDE`, `$2FEE`, `$33E8`, `$3681`, `$3768`, `$3BC0`,
  `$3BD1`, `$3BD8`, `$3D60`, `$BFC3`. No glue/cockpit/map instruction moves.
  Only repair data and the MRDELAY helper move relative to the previous build.
- Memory: see "Handing the work on" above (STR2Y now unpacks to `$5E00`, the
  `$E000` code may run to TORPA `$F600`). All gaps and asset bounds are checked.
- Original minefield observation (not ported here): stars appear only in a
  horizontal band, the star field cannot be steered once direction is locked,
  and mines can remain stuck on the screen (original bug; see the later minefield implementation).

Strategic battle messages:

- Original `$3E7E` prints at the exact ring transitions: first fully surrounded
  blue base, its 120-tick destruction, surrounded planet, its 255-tick end.
  All four use `$9BE5` with colours `$87`, rate 15 / 15 flips, and `$0930` siren.
- The joined map's SURROUND store slots call `GBTQUEUE` (same three bytes,
  preserves A/X/Y/status). `GBTEXT` drains one event per world tick through the
  old VDCMSG slot; its empty LDA/BEQ/RTS path has the same size and cost as before.
  FIFO depth is 8; saturated input drops the newest entry. Simultaneous events
  are serialized so each can be seen, instead of doing multiple heavy prints
  in one raster slot. LASTMSG is still maintained for the debugger.
- MOTHERSHIP ENGAGED IN BATTLE, MOTHERSHIP DESTROYED, JARALOBA IS SURROUNDED and
  JARALOBA CEASES TO EXIST all show with VDC off. Message 4 does not implement
  game over. Tests cover all four messages, their siren/timing, and a five-event
  tick with no late split writes or OVRUN.

Memory and integration:

The following records the initial repair integration. Current addresses and
available space are superseded by the 2026-11-07 Status/handing-on notes and the
complete memory map in `c128-game/README.md`.

- New high code remains at `$E000`, below TORPA `$F600`; small repair helpers also use checked padding gaps. Glue/cockpit/map code sizes
  and positions are unchanged. Existing BIT/JSR and JMP slots provide the hooks,
  with no additional idle flight/fight-frame cost.
- The map shares the cockpit's YLO/YHI/XLO/XHI tables at `$2D00/$2E00/$2F00/$2F28`.
  The freed `$3800-$3BBF` holds type-2/type-3 masters; type-1 stays at `$2900`.
  STR2X is at `$3E00-$3FFF`, formerly disabled-VDC names. Build asserts identical
  table contents/addresses, VDC off and all region bounds. Standalone map and
  cockpit programs retain their original layouts.
- The packed image now starts at `$5E00`, beyond glue ending `$5DF3`, and may
  overwrite live fighter slots. GINIT2 restores them after unpacking. The build
  checks the new glue/packed boundary and the `$7680` cockpit-art boundary.
- The torpedo decoder now distinguishes 1 MHz view time, the PAL 256-311 segment,
  and the wrapped 2 MHz blank; the old bit-8-only check allowed long copies past
  line 47. It yields by view line 142 / wrapped blank line 16. Busy frames may
  stretch the animation; full timing tests cover both hits and misses.
- Approach circle and opening jobs retain line-150/174 view checks and the
  line-256+16 centre deadline. DMA tests include continuous steering/fire,
  phase changes, successful kills and simultaneous battle messages.

### Enemy base proton ($916C / $CF04 / $CF8C)

Ported. The original arms at ring radius `$19`, only for an enemy base, and
repeatedly clears `$CF02` while still at that radius. Each subsequent `$CF04`
therefore restarts `$BBB2`'s launch noise and the largest animation frame until
the ring grows. Then 31 frames run backwards, `$AF80` through `$A080` inclusive
(not `$A000`), into shapes `$45/$46`. Sprites 5/6 are white at x `$A0`,
y `$8C/$A1`, expanded horizontally only, single colour and in front of the bitmap.
The endpoint sets the ship-hit flash, plays `$3350` and calls `$84D7` five times:
five shield points and five random working-system points. The base survives;
the rings finish, the map opens automatically, and immediate base re-entry locks.

There is no incoming-proton hitbox or steering/collision test: phasors cannot
shoot it down and steering cannot dodge it. `$FD` suppresses damage if forced
nonzero, but normal controls enable the deflector only in hyperspace. The port's
HDEF guard has the same forced-state effect; the normal base approach clears it.
A destroyed base does not launch or continue an attack. Friendly bases never fire.

Measured by running the original's `$909D` loop with DMA: active 43 frames,
including its radius-25 restarts. The port frame-locks the original pass counts:
43 DMA frames normally, 50 under sustained phasor/steering load (the ring takes
longer to grow past 25). It restarts once per frame while at 25, rather than the
original's variable loop-pass cadence (occasionally twice in a frame). Launch
and impact SID register sequences and every decoded frame match exactly.

ETSPR uses the mothership view hook and a SPRCROSS sprite wrapper (also through
HTSPR during the player proton), and installs ETVB only at radius 25; the decoder runs in the blank alongside MSVB. Flight/fight idle hooks and
all existing code/symbol addresses outside `$E000` remain unchanged. If the player proton overlaps, the blank skips the stars
while both jobs run to preserve the split budget. The enemy borrows `$6000-$607F`, independent of the player's proton slots, invalidates
SHLT/SHLK, and the next squadron reloads all fighter shapes from their masters.
DMA tests cover neutral and steering/fire runs, exact art/positions/SID/hits,
forced deflector, destroyed/friendly gates, protected sprite regions, full shape
reload, simultaneous player/enemy protons, map/lock, sprite visibility through
phasor work and zero late writes / OVRUN. Arrival test injections are synchronized between completed frames so they do not add cycles to a suspended
RADSTEP in mid-blank; timing checks themselves are unchanged.

Still deferred: game over, ratings and other
global consequences beyond the base cell/dead flag. Friendly beam requires no
active proton, blast or killed flag before repair. Opening/closing the map
during an unfinished approach still restarts that approach.

## Open questions

- A raster IRQ for the lower strip would remove its last late frames (about 0.2% in a
  tracked fight); the polled schedule is good enough for now.

Ideas beyond the original are [GitHub issues](https://github.com/Bencepapa/sentinel-1351/issues).


### Base preliminary positioning ($8C44-$8D56)

Enemy and friendly sectors now keep the hyperspace slot positions and show the
base on the long range scanner before the rings. `$E000` `MSPOS` runs through
the existing shape hook; the vertical-blank check is patched only while positioning is active.
The original fixes the scanner on slot 0: fire still fires the phasor but cannot
select another group. `$3736` / `$3776` / `$38E8` explicitly skip the cyan fighter
selection sprite in base mode (`$E1`); the base is a radar mark, with X/Y/Z readings.

The original $8C97 loop advances depth by 6 every pass. Every fourth pass it
checks alignment ($8E90) and steers unless the latched lock is set. Lock needs
exact 00 side and 00 up with the base in front; the fighter rush's 00-03 threshold
and $C848 closing acceleration do not apply. The exit ($8D1C) requires the base
in front and distance high byte below 6. $9054 then runs 143 x 20 settling passes,
with drift and scanner updates, resets $0F7F, and waits until it reaches 5 before
$8D56 calls $909D. Mines are now integrated by the later minefield work below.

With DMA, aligned near/far reference cases reach $909D in about 267/331 frames;
settling takes 193-194 frames and the five-count wait 67-72 frames. The port uses
up to five positioning passes/frame (with a raster deadline), 184 settling frames
with the minefield active (194 in the earlier standalone phase) and 70 wait frames, with
scanner/drift updates during the wait. This is a frame-locked approximation,
not a cycle-exact translation of the star/mines workload. Tests compare both
base types, 200 readings/radar positions, exact alignment thresholds and the
transition timing (within 10 frames), and count late split writes and overruns.

Arrival freeze regression (2026-11-06): the JS loader now applies the native
C128 KERNAL's `$FF00` limit (C64 loads retain the final page). The old direct
RAM copy loaded the `$FF05` tail successfully and hid the broken PRG layout.
Restoring that staging in a temporary build reproduces the failure on the first
positioning frame with DMA, for both base types and both input devices. The
fixed build stages the tail at `$D100`, copies it with MMU `$3F`, then restores
`$3E`. Full `HARRIVE -> SECTORIN -> MSECTOR -> MSPOS` regressions steer an
off-centre base into lock with joystick and mouse, require rings to start and
continue for 120 frames, preserve the HUD font, restore the blank hook and MMU,
and require zero late splits and overruns.

The scanner band's animation now remains active on the route into docking. Its
regression check requires exact restoration outside the band, valid gray shades
inside it and identical band rows, rather than the same animation phase. Docking
advances its report clock before optional noise work; the view noise budget is
40 iterations, keeping the existing typing, charging and DMA-rate checks intact.

Enemy-proton layout correction (2026-11-06): original shadows `$F1/$F2` and
`$F3/$F4` are X/Y pairs. Sprites 5/6 both use X `$A0`, with Y `$8C`/`$A1`:
the two 21-row shapes stack vertically. The previous port transposed X/Y,
placing the lower half beside the upper half. ETSPR now writes the correct
registers with identical code size/cycles; decode order, pointers, art and
horizontal-only expansion are unchanged. Regression checks compare all 31
frames with original `$CF04` and player TDEC, and replay the supplied pre-launch
save state with DMA, dumping per-frame pointers, bytes, X/Y and expansion to
`js/test/out/enemy-proton-saved-state-trace.json`. Memory margins remain 0 high,
66 packed and 1 glue byte; all bounds remain enabled.

Player proton/base overlap (2026-11-06, issue #15): ring work, centre drawing
and palette painting previously gated on any nonzero TPF, freezing the approach
behind an unfinished ring. These gates now allow flight (TPF=1); decoding keeps
its persistent source/output separately, while post-flight blast/flash (TPF>=2)
still excludes shared drawing scratch. Radius/phase cadence is unchanged. Two
small branch/comparison rewrites pay for the gates, keeping high code the same
size and all build bounds enabled. Memory left: 0 high, 66 packed, 1 glue byte.
The game tests replay the supplied C64 in-flight state with DMA and record radius
($43, loaded at $90F3), bias, phase countdown ($953D), phase ($953E), kill flag
($8C3E), flight and SID activity alongside the port. In the 18 remaining reference flight
frames, radius stays within one step and the phase countdown within four calls
(about eight frames); this retains the existing frame-locked approximation.
Endpoint-during-flight checks cover both base kinds. VICE x128 visual confirmation
remains with the user.


Friendly-base proton colour correction (2026-11-06, issue #16): `$BB81` leaves
`$BAD1=0` on any miss (phase 0 or no opening), and `$BBE4` immediately returns.
Neither friendly nor enemy misses change any of the 520 colour RAM cells in
rows 4-16, the border or background. Phase-1 hits with an opening paint those
cells orange (8), leaving border/background unchanged; the blast routine itself
does not restore their colour. The port incorrectly invented an orange flash
and restoration on misses. MSBLAST now clears TPF on a miss; the legacy MSFLASH
path is no longer entered. Padding preserves the saved-state entry addresses.
Successful base blasts now also skip the fighter blast's white restoration,
matching the original orange palette until scene cleanup.
DMA regression tests call the original directly, record every frame in
`js/test/out/base-blast-colour-trace.json`, and compare both kinds, phases and
pre-opening/opening radii. Hits retain the port's bounded row-fill latency
(up to seven frames), rather than the original's immediate whole-view fill.
Outside-$E000 symbol addresses are unchanged, and every build bound remains.
Current memory left: 0 high-code bytes, 68 packed bytes and 1 glue byte.
VICE x128 visual confirmation remains with the user.


### Minefield before the rings (2026-11-07)

Original trace (`m.dma=true`): `$FCE1/$FD3B` selects either base kind;
`$8C44` initializes `$CC31` before the scanner loop. `$8C97` calls `$CC71`
six times per main-loop pass. `$8D1C` tests slot 0 in front, distance high
byte below 6. `$9054` repeatedly calls `$9049`, setting the five spawn-delay
low bytes to `$FF`, so existing mines finish but new ones are suppressed;
it calls the mover once per settling pass. `$8D2F` continues it until the
`$0F7F` wait reaches 5, then `$909D` starts the rings. The original does not
clear the mine enable bits on that handover: survivors can freeze there.

Four mines use sprites **2, 4, 5, 6**, multicolour, horizontal expansion only.
Their initial shape is `$7C`; `$CD27` decrements it towards `$71` with the
original nested shrinking delays (minimum movement delay 6). They start at
y=`$8C`, with the original five-column spawn sequence and difficulty masks.
X drift is recomputed from the screen position (`$CE3A`); the shared toggle
moves y down on alternate mine updates. `$B988` steers mines horizontally,
scaled by size, independently of the base/star steering lock. Positions,
shapes, visibility and these carry/underflow quirks match in 72,000 isolated
original/port calls over both kinds and difficulties 0, 2 and 4.

An enabled mine reaching its last growth step hits without a VIC collision
bit: `$CD3B` calls `$84D7`, taking one shield and one point from a working
system, incrementing the hit counter, setting the ship-hit flash and starting
the second particle burst if available. The shared flash supplies the noise.
There is no score or energy award. The player's usual phasor still costs its
normal energy; `$B7BA/$3371` uses the low-byte 12-by-10 hit box, removes a mine,
starts the first burst when free and plays `$3350` noise, without a new flash
or a kill/energy bonus. Port `MNHIT` matches 155 boundary/centre cases and SID
writes against those original routines.

The minefield tunnel has a **star-generation rule and a raster-colour effect**.
`$D4` is nonzero, so `$F1E1-$F1F2` gives every new star y=`$69` (105) instead
of a random height. Existing stars gradually recycle into the band. `$8E90`
latches exact 00/00 in front; normal star steering then stops. The port
implements the same birth line and lock. To share the blank with mines, six of
the twelve stars alternate, using twice the fractional step rate; this
preserves the port's average speed, not the exact C64 star trajectories.

`c128-game/tunnel.asm` also ports the original's moving `$D020/$D021` bands.
Its eight raster positions are derived from the saved C64 table; the palette
is recalculated only at phase/fade changes. The IRQ is armed only while the
minefield hook is active, and MTOFF clears the VIC colours as it disables the
effect at ring handover. Final sprite-slot restoration runs from the blank
hook, not the visible-view pass, so it does not delay the lower cockpit split.

`MNVIEW/MNVB/MNFRAME` use only existing self-modifying view, blank and sprite
hooks. Idle flight/fights retain their direct hooks with zero extra per-frame
work. The original mover is translated instruction by instruction, with
private state/shadows; its original instruction-looking initial delay-table
bytes are retained. Work targets at most 30 mover calls/frame approaching,
15 settling, and yields at view/blank raster deadlines. This is a bounded
approximation of the original pass-based cadence. Installing twelve shapes
in 64-byte chunks adds entry frames; the settling counter is 180 while the
feature is active (194 restored afterwards), compensating most of that
latency and the raster-IRQ cost. DMA total-entry measurements are
port/original **267/267** and **340/331** frames for the enemy near/far cases,
**266/267** and **335/331** for friendly.
The existing ten-frame total-arrival tolerance remains unchanged.

Art is packed in 128-byte frames (398 bytes), decoded only on base entry;
`$6000-$62FF` temporarily holds the twelve mine shapes. Its previous 768 bytes
are saved at `$F3F9-$F6F8` and restored in bounded pieces in the final fourteen
wait frames. No font, cockpit art, scanner, barrel, shot, map or persistent
master region is used as storage. The fighter cache is invalidated for any
interrupted approach. Closing/reopening during cleanup finishes restoration
before loading again. Build checks cover the reservation, packed-art size,
backup size, sprite limit, every earlier bound and the native LOAD limit.
The old "3 KB still free" assertion now checks occupied plus free capacity
of that same reservation; the separate end bound checks actual consumption.

**Frozen-mine choice:** do not retain stale sprites across the rings. Their
originally harmless frozen artwork would become unrelated sprites after
those slots are restored or reused by the incoming proton. All mines are
hidden for the bounded cleanup tail and the old direct hooks return before
the rings. Ordinary original movement/counter quirks are retained.

`js/test/mines.js`, called by the "game:" group, also verifies original and
ported band birth, locked steering, live damage, all decoded art bytes,
protected/borrowed assets and DMA timing through long fields and handover.
Trace: `js/test/out/mine-step-trace.json`. VICE x128 visual comparison remains
with the user: band width/speed, mine sizes/colours, shooting/dodging, hit
noise/flash, the short cleanup tail and then both base sequences. Frame
cadence and the cleanup tail are deliberate approximations; this is not a
new cycle-exact C64 star/mine engine.

Final verification: `python c128-game/build.py`, `python js/build.py`,
`python js/bundle.py`, and `node js/test/run.js` all succeeded, the latter
ending **"all checks passed"**. The final 46 game boots retain the free-range
pattern; all new minefield/handover/map-pause traces report **0 late writes,
0 OVRUN**. Full log: `js/test/out/minefield-regression.log`. Generated PRG and
browser bundle are current; nothing was committed or pushed.

### Minefield steering and band follow-up (2026-11-07)

The original `$8CB2` writes `$88` to the base's vertical high byte on every
positioning pass. The port omitted this, so vertical input could move the base,
leave a nonzero up reading and prevent even a side reading of 00 from locking.
`MNPASS` restores that constraint; `MNSTEER` ignores vertical direction bits.
`MNSTARSTEER` also ignores pitch while preserving horizontal steering and the
latched lock. These helpers use same-size replacements in the low code; all
existing low symbol addresses and the glue remain fixed.

The minefield calls `$8E90`, which requires all four cached side/up digit codes
at `$372C-$372F` to equal `$70`, with `$2C43` reporting the base in front. It
has no depth threshold. Readings 01 through 03 do not lock: `$C848` is the
fighter approach's different check. `$8E8F` stays latched even if subsequent
readings change or the base moves behind; `$8C44` clears it on a new approach.
Depth high below 6 is the separate exit condition at `$8D1C`, not the lock.
The tests now explicitly reject 01, 03 and 04 as well as accepting 00.

Sustained left input over 60 DMA frames at the same starting coordinates:
original joystick 65 steering calls, coordinate delta 1463; mouse held mask
66 calls, delta 1443; port 60 calls, delta 1413 for either input. These are
1.083/1.100/1.000 updates per frame and 24.38/24.05/23.55 coordinate units per
frame. Both games end with side 11 and up 00. The original is at least as fast;
no artificial slowdown was added. The port remains a bounded frame-based
approximation, and this measurement covers this reproducible starting case,
not every mine/shot workload. `mine-steering-rates.json` records the results.

`$D4` stays set across `$909D` and is cleared at `$8D78` after the ring sequence
returns. `MNRINGS` now releases mine sprites and restores their borrowed art
without removing the horizontal birth-line hook. `MNOFF`, on sequence exit,
restores random star births. Thus the band survives the base's visible rings.
The intentional frozen-mine cleanup choice is unchanged.

Earlier-stage build memory (before the parity corrections): 109 resident bytes, 351 packed-load bytes,
and 1 glue byte. The user still verifies the visual result in VICE x128.


### Minefield/base parity corrections (2026-11-07)

Original measurements use the JS C64 machine with DMA enabled. `$8C7C-$8C88`
installs cursor limits `$87..$A5` (135..165), centre `$91` (145): 10 pixels
above and 20 below, rather than the apparent roughly 50-pixel range. The
patched mouse and joystick share CLAMP; tests compare every step in both
vertical directions. `$8E20` restores `$58..$AD` after the sequence. The port
installs these limits when the mine assets become ready, retains them through
rings/repair/destruction, and restores its normal centre 129 at sequence exit.

The entry message was erased by APINIT's LRCLEAR, then overwritten by MSPREAD
while MSGON kept recolouring the row. Base initialization now skips APINIT
(the base uses no selection blip). MNREAD obeys the original `$382D` MSGON
check. Both entry texts retain their characters across all ten flashes. The
original's five ticks at one tick/four frames correspond to 20 port frames;
frame comparisons cover all 200 frames, yellow 7/brown 8, then light green 13
and the scanner takes over. These are the original colour nibbles, including
the brown that can appear red on some palettes. Exact 00 steering lock stays.

At jump acceleration `$B3F6`, the original remains in short range with a blank
readings row. Its former contacts rapidly depart downward as their depth is
pulled back; this is original behaviour, not a C128-only artifact. `$B58B`
switches to long range after acceleration, then lays out the destination and
sets its vertical readings level. The port retains its existing acceleration
cleanup and destination-scanner sequence. No new radar effect was added.
Its bounded cleanup is not a pixel/frame recreation of the C64's old contacts.
The existing integrated jump tests require no stray contact during the jump,
correct destination groups/readings and retained coordinates at arrival.

Original `$E1` suppresses normal IRQ star steering in the whole base sequence,
and the later base loops contain no `$39C1` steering call. The port previously
restored normal star steering at the mine/ring handover. MNRINGS now retains
the MNSTARSTEER hook; only MNOFF restores the flight hook. The mine phase still
allows sideways turning until the existing exact-00 latch; all later phases
remain locked, including repair and destruction.

The original mine/settling loops launch armed phasors at `$8CA3`/`$908A` but
never sample `$FDE5` for torpedoes. The ring loop samples SPACE at `$9136`;
it has no phasor-launch call, nor do the later enemy-proton/repair loops.
MNINPUT clears phasor state after mine/settling; MNREQUEST accepts protons
only during rings (states 2/3), or normal flight. Mine/settling refusal is
silent, consumes no proton, and works for SPACE and the shared both-button
request. Ring requests still follow the existing zero-proton click, hidden
phase and radius rules. Input is hooked only while this sequence is active;
MNOFF restores the direct INPUT call and preserves the caller's X sector index.
No new polling or wrapper runs in idle flight/fights.

Memory: resident minefield `$EA16-$F6F8`, backup `$F3F9-$F6F8`, **0 high,
253 packed and 1 glue byte free**. Scratch aliases share only disjoint lifetimes:
load decoding, sprite placement, mine passes, hit testing and star updates.
All 2,206 fixed lower symbols, staging/load bounds and TORPA `$F6F9` remain.
VICE x128 visual confirmation remains with the user; C64 departing-contact
cleanup is retained as a bounded approximation rather than claimed pixel parity.


Parity regression calibration: the same-size TCOL deadline operand is 38
(previously 34), so the bounded friendly-base orange fill still reaches all
cells within the existing six-frame test limit after the active input hook.
The enemy growth reservation is one frame in 64 (previously 16); actual
original/port ring durations and incoming-proton timing remain regression
checks. MRNBUDGET gives the 2 MHz repair-noise slot 60 iterations (previously
52), retaining its line-8 start deadline and all split/OVRUN checks; the
first damaged-system sample is 149.4 versus 167.4 original writes/frame.
The targeted repair suite passes, including restoration and both damaged and
working ships. These operand changes preserve every lower symbol address.
The test's firing stress now expects no phasor at the base, and its miss
shot is issued earlier because refused phasors no longer slow the approach.

`js/test/mine-parity.js` also loads the supplied C64 minefield save in
`briefs/ref/c64-minefield.state.json`; its 160-frame DMA input trace is written
to `js/test/out/mine-parity-saved-state.json`. Synthetic comparisons retain
mouse/joystick clamp steps, both entry messages, SPACE/both-button phase
gates and the original acceleration radar trace as separate reproducible cases.

Final verification: python c128-game/build.py, python js/build.py, python js/bundle.py and node js/test/run.js all pass. Full-suite log: js/test/out/minefield-parity-complete.log (all checks passed). New base/minefield and held-input repair scenarios report 0 late split writes and 0 OVRUN. No commit or push.


### Supplied minefield states: second parity round (2026-11-07)

The reference in briefs/ref/c64-minefield.state.json is now loaded by
js/test/mine-parity-states.js, called from the existing game parity group.
The C128 snapshot contains older executable RAM (the resident region differs);
there is no matching old PRG alongside it. The test recreates the friendly
approach through the current SECTORIN and lets its asset loading complete,
then resumes the reference coordinates, cursor and remaining message clock.
Neither supplied state is modified.

All 120 cursor updates match exactly for each direction with both mouse and
joystick: X 0..254, Y 135..165. The saved Y=129 is initially outside the new
limits; the original does not snap it into range without movement. Live DMA
replays cover left/right/up/down, fire, joystick up+fire, SPACE and both mouse
buttons. Their cursor positions differ by at most one input frame because
the two frame loops poll at different points. The remaining seven message
flashes keep their text and match colours, expiry and row ownership every tick.
An aligned continuation obtains the actual 00 reading and lock at reference
frame 128 / port frame 130, then runs both real settling/ring transitions with
left+fire held: star steering stays locked and neither launches new phasors
after the mothership appears. Generic flight STEER calls in the port still
update unused fighter coordinates during rings; they do not steer the stars
or the procedural mothership. The trace distinguishes that from MNSTEER.

One new discrepancy was exposed: holding both mouse buttons fired phasors in
the port while the C64 v10 patch suppressed them. MNINPUT now clears FIREFLAG
for that chord, using MPRES so joystick up+fire still works. Minefield proton
refusal remains silent with unchanged ammunition; single-button fire still
works there. The hook is installed only during the base sequence and normal
flight retains its original direct INPUT slot.

The added bytes are paid for by leaf-only scratch at PTR ($FB/$FC): mine
sideways displacement and sprite display masks use $FB; the phasor mine-hit
mask uses $FC across HITBOX, which preserves PTR. None makes nested pointer
calls while live; persistent packed-art decoder counters keep their original
storage. Every fixed lower symbol and all build bounds remain checked.
Memory before the raster-colour effect: **1 resident / 246 packed / 1 glue byte**, resident end $F6F7,
backup $F3F8-$F6F7, PRG end $DF8D.

Per-frame source/port traces: js/test/out/mine-parity-saved-comparison.json.
The existing original acceleration-radar trace and integrated destination-radar
checks remain: old C64 contacts depart downward in short range before the
destination scanner switches on. The port's bounded contact cleanup and
main-loop mine/shot cadence remain approximations, not pixel/frame parity.
For example, held fire launches 7 C64 versus 5 port phasors in 120 frames.
VICE x128 visual confirmation remains with the user.

Final supplied-state validation: python c128-game/build.py, python js/build.py,
python js/bundle.py and node js/test/run.js all pass. Full-suite log:
js/test/out/minefield-parity-states-final.log (all checks passed; 71 game boots
retain the free-memory pattern). Every new live DMA state replay and handover
reports 0 late split writes and 0 OVRUN. No commit or push.

### Raster-colour tunnel follow-up (2026-11-09)

`c128-game/tunnel.asm` now ports the original moving `$D020/$D021` bands in
addition to the minefield's y=105 star-birth rule. Eight IRQ writes are compared
with the original across 256 phases; maximum line drift is 2. Palette work is
limited to phase/fade changes, and the line table omits the original's repeated
16-byte constant run. The tunnel starts with the loaded minefield hooks and
stops at ring handover; MTOFF clears both VIC colour registers. The last mine
sprite restoration is serviced from the blank hook, keeping the view and lower
cockpit split on time.

The final settling interval is 180 frames while the feature is active (194
afterward); the 80/94 entry reaches the rings in 340 port / 331 original frames,
within the existing ten-frame allowance. `node js/test/run.js` ends with **all
checks passed**: the full suite, saved-state steering/fire through band wraps,
0 late split writes and 0 OVRUN. Build margin is **9 high / 88 packed / 1 glue**
byte. The user's VICE x128 replay should recheck the supplied turning/fire
scenarios and the final colour cleanup against the reported screen artifact.
Nothing was committed or pushed.

2026-11-10: the white strip under the HUD was the cockpit's hit flash
(`FLASHC`, drawn from line 76 to the first band); the tunnel now flashes as the
original (`$139A`/`$1311`: one whole-tunnel frame per step, middle strip keeps
the colour). The exit fade is a phase-locked level (`MTEXIT`, `$0F80`) and the
last settling stage is held until its level 5 (`$8D3E`). The IRQ waits for a
boundary on the next line (C64 `$0F08`); before, phases 1-2 of every 16 lost
the lower half of the chain. See `c128-game/README.md`.


## Game endings (2026-11-11)

`c128-game/ending.asm` implements shield death, strategic planet loss, and
victory, followed by large flashing bitmap text, rank/class, and restart.
Victory follows `$F5B9`: every sector must be empty or a friendly mothership,
all four pending attacks must be clear, and the flight loop must be active.
The original 60-qualified-check countdown is retained (one poll per eight port
frames); reset comparisons force the last check, as in the C64 trace.
It does not interrupt a map, jump, approach or docking sequence. Death stops
input, the tunnel IRQ, the base hooks and enemy firing before the 255-frame
flash. RUN/STOP retains the program's normal exit behavior. (Superseded
2026-11-17: there is no exit; RUN/STOP does nothing.)

The `$F440-$F5B7` rating is relocated instruction for instruction, including
its arithmetic quirks and low-difficulty rank mask. The eight rank names,
four death reports and CLASS digit come from the original. Phasor shots,
hits, kills, energy and protons feed the rating. Original initialization
biases (one kill and 173 energy units) are applied to the rating copy only.
The extra unit counted when a full energy meter wraps is retained for both
completed repairs and the final victory tally.
The death path's HUD clear makes the final energy tally count 27,776 units;
the port retains that quirk, without corrupting the live HUD counters.
Bitmap letters match `$0816` pixel for pixel (pixel value 2); stars use 1,
so they preserve letters. The letter palette cycles red/orange/light red/
purple/brown through the original `$189B` values. Voice 2 uses `$3350`'s
noise setup and voice 1 uses `$274C`'s pulse setup and `$15E7`'s subtraction
sequence, bounded to 24 rattle steps per frame.

Space: no existing lower code moves. New ending code occupies
`$0200-$0C5E`; `$0200-$0C5F` is borrowed, saved/restored through the disabled
VDC's first 16K. A new loader at `$1C10-$1CFF` saves the workspace and copies
its load-time image from `$E000-$EA5F` before the normal high unpacker runs.
The VDC also holds reset snapshots of mutable resident code/state, cockpit
art, screen matrices and the protected bottom sprite slots. Proven immutable
init helpers, retired decoder code and compressed art/streams are excluded.
The minefield's overwritten movement streams are explicitly decoded on reset.
The original low-RAM backup under I/O remains intact. The first 74 retired
MSUNPACK bytes now hold `end-events.asm`: damage/planet hooks arm ENDVIEW,
and kills/base cleanup first check whether any enemies remain. Idle flight
calls VIEWWORK directly; no end-condition polling is added to ordinary frames.
The low archive grows by one byte; the tunnel staging moves to `$DCD5`. All previous bounds and
2,206 frozen lower symbols remain checked. Margins: 2 high / 91 packed /
1 glue, plus 1 ending-workspace / 0 loader / 13 VDC bytes. VDC RAM is now
reserved for this snapshot; do not enable the second display over it.

DMA comparisons: 240 rating cases across all difficulties, both outcomes,
planet loss, bases and all statistical inputs; original bitmap letters and
SID setup; death scene/report timing; input/timeout restart; workspace exit
restoration; protected sprite and movement-stream restoration; and the
supplied low-shield scenario. That supplied JSON is actually `program: game`,
`model: c128`, so its public state is recreated in current code, while the
original is traced from `c64-minefield.state.json`.

Reference death: scene +254, report entry +334, rating +612. Port report
starts +612 after its 255 inclusive flash frames; the rating itself follows
within twelve frames of the original (the report text is drawn as one bounded job). Original automatic
resets: 10,410 death / 22,679 victory frames; port: 10,411 / 22,679.
Held-button reset: original 715/653, port 712/654 (death/victory). Original
waits count main-loop passes; the port models these measured waits in frames.
The rattle cadence and six-frame letter-colour cadence are bounded schedules,
not a cycle-for-cycle recreation of the original's variable main-loop rate.
VICE x128 visual/audio confirmation remains with the user.

Builds and full-suite verification are recorded in
`js/test/out/game-end-all-checks.log`; original trace and reset comparisons are in
`game-end-original.json` and `game-end-reset-comparison.json` in that directory.
No commit or push.

## Game-end display fixes (2026-11-15)

The full-screen ending handover and restart now use invalid VIC mode `$7B`
(black, with bad lines retained) while clearing/rebuilding display memory.
Previously `$3B` exposed the old bitmap sprite slots/cockpit art during the
clear, and exposed the partially restored matrix/art during the VDC copy.
The completed title switches back to `$3B`; the flight loop restores its own
raster splits after restart. Death and victory share this path.

The HUD's rightmost column was an older port bug, also present on `main`:
`SHOWSEC` wrote character `$7A` after the leading zero, displaying `0..01`.
The original `$FD7F-$FD99` explicitly formats column 10 as `10`; all 60 sectors
now match its bytes, and leaving column 10 resets the tens digit.

The fixed-address `SHOWSEC` slot calls a helper in unused CPU-only padding
`$5258-$52AB`, immediately after the 600-byte matrix master. The ending energy
hook also lives there to free ending workspace. No existing lower symbols move;
build bounds cover the new chunk. Margins: 2 resident / 91 packed / 1 glue,
32 ending-workspace / 0 loader / 13 VDC bytes, plus 84 unused helper bytes.

DMA regressions in `js/test/game-end.js` stop at the actual clear and VDC restore,
check the black mode, dump screen/colour/charset/bitmap memory and
`$D018/$D011/$DD00` to `js/test/out/game-end-*-registers.json` and companion
`.bin` files, and compare both title bitmaps with the original renderer.
`end-fixes-before.log` records five failures when the old sector bytes and visible
transition mode are reinstated in RAM; the same checks pass with the fixes.
The screenshots `game-end-death-title-vic.png` and
`game-end-win-title-vic.png` show the settled displays. VICE confirmation of the
reported visual glitch remains for the user.

Validation: `python c128-game/build.py`, `python js/build.py`,
`python js/bundle.py` and the full `node js/test/run.js` pass.
`js/test/out/game-end-fixes-all-checks.log` ends with `all checks passed`;
84 game boots retain the free-memory pattern. Victory automatic restart is
22,679 DMA frames, matching the C64 reference exactly. No commit or push.

## Original victory screen (2026-11-17)

Original: `$2D92` calls `$F5B9` every 64 loops; after 60 qualifying checks
`$F5ED` fills the matrix, `$F6A7` refills the energy a unit a pass (counting
`$F436`), `$F635` closes the map (`$FBFB`), draws the 11 rows at `$D100`
(cell rows 4-14) hidden (matrix `$10`), reveals rows 4-16 (`$14`), `$D505`
draws the numbers; `$F3CE` rates and prints rank/CLASS on row 15; `$F606-$F631`
waits (fire once `Y < $C8`, or the outer counter). The ENDROW question is
resolved: rows 4/6 for the titles and 15 for the rank, as in the original.

Port (`ENDWINSTART`/`ENDWINFRAME` in `ending.asm`): runs in the frame loop's
3D-view time, one bounded job a frame, raster-limited printing from a VDC
text template; input off as in death; MAPCLOSE wipes the view; stars use the
protected pixel-1 plotter (`gplmode`/`germode` slots, in the reset snapshot).
`$D505` quirks kept: leading-zero rules per row, PHASORS always two digits,
the `$EA00` overflow mark/60000, and the energy shown one unit less (its
`$D1F0` call starts with carry clear). Timing vs the supplied save (frames from
the trigger, original/port): energy full 28/29, reveal 53/54, rank 56/57,
held-fire restart 584/584, automatic restart 19,040/19,039. Rows 4-15 match the
original pixel for pixel; 0 late splits, 0 OVRUN. Not ported: the original's
1351 interrupt moves the crosshair during the wait; ported since (issue #20,
`ENDCROSS`: the crosshair and guns follow the mouse or joystick, nothing fires).

Memory: the reset snapshot no longer copies `$4400-$4BFF`/`$7680-$7FFF`
(equal to the PRG's bytes at snapshot time); run-length masters in a VDC
payload restore them. The death reports and rank names moved into the same
payload (unpacked into hidden text rows `$4900-$4B13` when needed), and the
freed VDC bridges small snapshot gaps (23 descriptors instead of 44, never
through I/O). Cheapest further room if needed: move death-only ENDALARM/
ENDRATTLE/ENDFLASH (121 bytes) into the payload, or reserve less VDC slack.
Validation: `js/test/out/win-screen-all-checks.log`. VICE x128 confirmation
remains with the user. No commit or push.

## No return to BASIC (2026-11-17)

The user's decision, after RUN/STOP's exit to BASIC hung in VICE: the game does not
return to BASIC, and BASIC's memory (zero page, `$0200-$1BFF`, bank 1 with BASIC 7's
variables and strings, the KERNAL/BASIC vectors) is the game's.

- **RUN/STOP does nothing.** The frame loop's check (`LDA CIA1PB / BMI nostop`) keeps
  its bytes and its branch, so a frame without RUN/STOP takes exactly the same cycles;
  with RUN/STOP held three NOPs replace the old `JMP EXIT` and the SPACE check follows
  as usual. The only restart is the game-over reset (`ENDRESET`, unchanged). A soft
  reset on RUN/STOP was not chosen: it would have to stop whatever runs at that moment
  (tunnel IRQ, a package load, hyperspace, a base sequence) the way `ENDQUIET`/`ENDSTOP`
  do at a death, a new path with its own risks; resetting the machine leaves the game.
- **Removed**: `ENDRESTORE` (loader); `B1INIT`'s copy of `$0200-$1BFF` into bank 1
  (`B1LOW` `$1000-$29FF`), its save of the stub page, the PCRs and bank 1's vectors
  (`B1STACK` `$2A00`, the `B1TEMP` page at `$FE00`); the cockpit's `EXIT` routine and
  START's saves of the caller's state (both turned into free space of the same size by
  `build.py` patches: no cockpit address moves, `EXIT`/`SPRCROSS`/`cpc` are where they
  were); `ENDVDCBLANK`'s save of `PTR` (5 bytes, left as free space so that
  `ARROWS`/`ARPIX` keep their addresses); the build's reservation of bank 1's
  `$F000-$FEFF` (BASIC 7 strings). `B1INIT` still installs the stub, sets PCRA `$3E`/PCRB
  `$7F` and bank 1's vectors (`NMIB1`), and loads the manager, the ENDING package and
  the payload. The bank-1 layout of the store is unchanged (snapshot `$2C00`, payload
  `$4D00`, streams `$6400`, MINES `$7000`, ENDING `$7E00`), and so are the snapshot's 22
  descriptors (the gap-bridging budget still uses the old 16 K VDC formula, which
  reserved `$0A60` bytes for the EXIT copy: the reset restores exactly the bytes it did).
- Moved: only `ENDQUIET` and `ENDSTREAMS` (in the loader page, `$1CB3`/`$1CD1` ->
  `$1C54`/`$1C72`; two `JSR`s in the ending core follow). Every other symbol keeps its
  address; the PRG differs only in the loader page, the two cockpit holes, the 5-byte
  helper hole, those two core operands and the init staging (`B1INIT`, which is 84 bytes
  shorter: the PRG ends at `$F8DE`).

Free memory now (bytes; "before" is the build just before this change):

| Area | Free now | Before | Where |
|---|---|---|---|
| Zero page | **248** | 0 (BASIC's/KERNAL's) | `$02-$2A`, `$2D-$FA`, `$FF` (the game uses `$FB-$FE`; the relocated rating, original `$F440`, uses `$2B/$2C` as its temp, as the original does) |
| Stack page (common RAM) | **107** | (not advertised) | `$0155-$01BF`, below the stack (lowest SP measured `$EA`) |
| `$0200-$0C5F` (core `$0200-$0556`) | 1,801 | 1,801 | `$0557-$0C5F`, every mode |
| BASIC's free ML area | 14 | 14 | `$1A0A-$1A0F` (6), `$1BF8-$1BFF` (8) |
| Loader page | **109** | 14 | `$1C93-$1CFF` (`ENDRESTORE` was here); `$1C00-$1C3A` (BASIC stub, `ENDINIT`) is dead after init |
| Resident cockpit holes | **165** | 0 | `$1D14-$1D58` (69, START's saves), `$1F79-$1FD8` (96, the old EXIT) |
| Helper pad | **8** | 3 | `$52C0-$52C4` (5, `ENDVDCBLANK`'s PTR save), `$52FD-$52FF` (3) |
| Old ARRSTEP block | 6 | 6 | `$5B1B-$5B20` |
| Glue | 1 | 1 | `$5DFF` |
| High (after MINES) | 2 | 2 | `$F6F7-$F6F8`, every mode |
| Packed margin (load time) | 168 | 168 | before `$7680` |
| S1 / ENDING package | 1,563 of S1 while ENDING is in; 130 of its 8 bank-1 pages | same | ENDING `$E970-$F0ED` (1,918); S1 `$E960-$E96F`, `$F0EE-$F6F8` |
| Load window (staging) | **1,569** | 1,485 | PRG now ends `$F8DE` (was `$F932`): `B1INIT` 111 bytes (was 195) |
| Bank 1 | **47,861** | 36,864 | `$0400-$2BFF` (10,240), `$5500-$63FF` (3,840), `$6700-$6FFF` (2,304), `$7D00-$7DFF` (256), `$8600-$FEFF` (30,976), `$FF05-$FFF9` (245) |
| VDC RAM | 16 K | 16 K | unused (display blanked) |

Dead but left in place: `SAVMMU`-`SAV1D` (`$28A3-$28B0`, 14 bytes; 12 of them are in the
reset snapshot, so they could hold reset-initialised variables).

Tests: the EXIT tests are gone (`run.js` "normal EXIT restores...", "EXIT restores the
stack page...", `game-end.js` "RUN/STOP restores every borrowed ending-workspace byte").
New: init writes no copy of BASIC's RAM, stack page, vectors or PCRs into bank 1 and
leaves BASIC 7's bank-1 areas alone; RUN/STOP held for 100 frames in flight and over
the map does nothing (the old EXIT and START holes are never executed, MMU stays `$3E`,
the map still opens); RUN/STOP held from a death and from a victory to the reset gives
the reset on the same frame as without it, then a fresh game. Every game boot now also
fills the new free areas (loader tail, both cockpit holes, the 5 helper bytes, zero page
`$02-$2A`/`$2D-$FA`/`$FF`, the stack page `$0155-$01BF`) with `$A5` and checks them
across all scenarios (a loaded save state re-arms the fill). The first run of that check
found the rating's `$2B/$2C`: the relocated `$F440` keeps the original's zero-page temp
(so before this change an ending also wrote BASIC's `$2B/$2C`). Validation: `python c128-game/build.py`, `python js/build.py`, `python js/bundle.py`, full `node js/test/run.js` ends with "all checks passed"; ending timings unchanged (death report/rating 613/615, victory 29/54/57, resets 711/10410/584/19039 DMA frames), 0 late splits / 0 OVRUN in every DMA scenario. No commit or push.

VICE x128: RUN/STOP in flight, over the map, in a base sequence, during the death flash
and on the victory screen should do nothing; the death and victory endings and their
restarts as before.
