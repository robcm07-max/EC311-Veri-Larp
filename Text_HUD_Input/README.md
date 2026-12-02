# Text, HUD and Input — Person 4

Subsystem of **EC311-Veri-Larp**, a Pokémon-style creature battle on an FPGA.

This directory contains everything Person 4 owns: the button input chain, the
8×8 font, the text renderer, the HP bars, the numeric HP display, the battle
menu, the battle message system, the party indicators, and the HUD that ties
them together. Nothing outside `Text_HUD_Input/` was modified — `FSM_Verilog/`,
`csv_stuff/`, `stats_rom.v` and `write_ROM.py` are untouched.

---

## 1. What this subsystem does

| Responsibility | Where it lives |
| --- | --- |
| Synchronise, debounce and one-shot four buttons | `rtl/btn_debounce_pulse.v`, `rtl/button_input.v` |
| Remember which move the player is pointing at | `rtl/menu_nav.v` |
| 8×8 bitmap font | `rtl/font_rom.v` (generated) |
| Per-pixel character rendering | `rtl/text_renderer.v`, `rtl/text_buffer.v` |
| Fixed strings without a buffer | `rtl/string_renderer.v` |
| HP bars with proportional coloured fill | `rtl/hp_bar.v` |
| Binary → decimal, and `"23/40"` | `rtl/binary_to_decimal.v`, `rtl/hp_numbers.v` |
| Creature and move names | `rtl/name_rom.v`, `rtl/move_name_rom.v` (generated) |
| Battle message templates | `rtl/message_rom.v`, `rtl/string_rom.v` (generated) |
| Party indicator glyphs | `rtl/party_indicators.v`, `rtl/party_from_faints.v` |
| Composing the whole screen | `rtl/hud_composer.v` |
| The HUD as one block | `rtl/hud_top.v` |

---

## 2. The one big idea: a character screen

Composing a sentence like `Gengar used Shadow Ball!` means knowing where one
word ends and the next begins. That is trivial in software and awkward in
hardware — and completely impossible to redo for every pixel at 25 MHz.

So the HUD is built the way a **text-mode video card** is built:

```
                    ┌──────────────────────────────────────────┐
 main_fsm state ───▶│ hud_composer   "the painter"             │
 (names, HP,        │  walks the screen once per frame,        │
  msg_id, cursor)   │  one character per clock, resolving all  │
                    │  the variable-length name/number/message │
                    │  lookups as it goes                      │
                    └──────────────────┬───────────────────────┘
                                       │ write port (1 char/clock)
                            ┌──────────▼───────────┐
                            │ text_buffer          │  40 × 30 chars
                            │ 1200-byte char RAM   │  = one block RAM
                            └──────────┬───────────┘
                                       │ read port (1 char/pixel)
 pixel x, y ──────────────▶┌───────────▼───────────┐
                           │ text_renderer         │──▶ text_pix
                           │  char → font_rom →    │
                           │  one pixel            │
                           └───────────────────────┘
```

The expensive work happens **once per frame**. The per-pixel path is nothing
but one RAM read and one font ROM read. That is why the HUD costs almost no
logic and meets timing comfortably.

### Why it repaints during vertical blanking

The painter's first pass blanks every cell. If it looped continuously, the VGA
scan would keep catching cells that had been erased and not yet rewritten, and
the HUD would flicker badly. (This actually happened during development —
`tb_hud_top` caught it.)

Instead the painter runs **exactly one pass per frame**, started by a
`frame_start` pulse at the beginning of vertical blanking:

| | |
| --- | --- |
| Vertical blanking on 640×480 @ 60 Hz | 45 lines × 800 = **36 000** pixel clocks |
| One full repaint, measured in `tb_hud_demo_top` | **330** pixel clocks (0.9 %) |

The screen is therefore never read while it is half-written. The inputs are
also **snapshotted** when the pass starts, so one frame always shows one
consistent instant of the battle, never a mixture of two.

> **Integration requirement:** `frame_start` must be driven. If it is tied low
> the painter never runs and the HUD stays blank.

---

## 3. Screen layout

Logical resolution **320 × 240**, font cell **8 × 8**, so the screen is exactly
**40 columns × 30 rows**. At 640×480 each logical pixel is a 2×2 block, so the
compositor just drops the low bit of each physical counter.

The coordinates come from the rules spec section 7, "Positions in 320 x 240
pixels", which is the shared layout sketch Persons 2 and 3 place sprites
against. At 8 pixels per character cell:

| Spec says (pixels) | In 8x8 cells | Owner |
| --- | --- | --- |
| enemy name/HP box at x 16, y 16 | col 2, row 2, 18 x 5 | **Person 4** |
| player name/HP box at x 168, y 112 | col 21, row 14, 18 x 5 | **Person 4** |
| text box at x 8, y 168, 304 wide, 64 tall | col 1, row 21, 38 x 8 | **Person 4** |
| enemy sprite at x 208, y 16 | col 26, row 2, 8 x 8 | Person 3 |
| player sprite at x 48, y 88 | col 6, row 11, 8 x 8 | Person 3 |

The HUD claims **exactly those three rectangles** and nothing else, which
`tb_hud_demo_top` checks pixel by pixel over whole frames. Neither sprite
area overlaps a HUD box.

This is the real output of `tb_hud_top` (box glyphs shown as `+ - |`, party
dots as `o` active / `O` alive / `x` fainted / `_` unused):

```
      col 0         1         2         3
          0123456789012345678901234567890123456789
 row  0  |                                        |
      1  |                                        |
      2  |  +----------------+                    |   enemy box, x16 y16
      3  |  |Snorlax   oOO___|                    |     name + party dots
      4  |  |HP [===========]|                    |     label + HP bar
      5  |  |244/244         |                    |     numeric HP
      6  |  +----------------+                    |
      7  |                                        |
      8  |                 (enemy sprite, P3)     |
         ...                                      ...
     11  |   (player sprite, P3)                  |
     12  |                                        |
     13  |                                        |
     14  |                     +----------------+ |   player box, x168 y112
     15  |                     |Gengar    oOO___| |
     16  |                     |HP [===========]| |
     17  |                     |200/200         | |
     18  |                     +----------------+ |
     19  |                                        |
     20  |                                        |
     21  | +------------------------------------+ |   text box, x8 y168
     22  | |                                    | |     304 x 64
     23  | |What will Gengar do?                | |     message, 36 columns
     24  | |                                    | |
     25  | | > Lick              Shadow Ball    | |     move slots 0 and 1
     26  | |   Dream Eater       Nasty Plot     | |     move slots 2 and 3
     27  | |                                    | |
     28  | +------------------------------------+ |
     29  |                                        |
```

Three details come straight from the spec rather than from taste:

- **One bottom box, not two.** The spec gives a single text box 304 x 64, so
  the message line *and* the 2 x 2 move menu live inside it.
- **The message is one line of at most 36 characters** (longest real case
  32). The text column is exactly 36, and `gen_messages.py` refuses to
  generate a message that would exceed it.
- **The move menu is a 2 x 2 grid**, with slot *k* at grid row `k[1]` and grid
  column `k[0]`, reading `move_name_rom[{player_creature, k}]`.

### The creature roster

Both name ROMs are **generated from `csv_stuff/`**, so the HUD can never drift
from the data Persons 1 and 3 use. The six creatures and all 24 move names
match the rules spec section 3 and 4 exactly; `tb_hud_top` asserts the
rendered names on screen.

| ID | Name | Team (spec section 1) | Moves (slots 0–3) |
| --- | --- | --- | --- |
| 0 | Gengar | **Player, 1st** | Lick, Shadow Ball, Dream Eater, Nasty Plot |
| 1 | Lickitung | Enemy, 2nd | Lick, Stomp, Power Whip, Howl |
| 2 | Snorlax | **Enemy, 1st** | Tackle, Body Slam, Hyper Beam, Belly Drum |
| 3 | Pikachu | Player, 2nd | Quick Attack, Thunderbolt, Thunder, Work Up |
| 4 | Wobbuffet | Enemy, 3rd | Counter, Mirror Coat, Destiny Bond, Meditate |
| 5 | Caterpie | Player, 3rd | Tackle, Bug Bite, Struggle Bug, Sharpen |
| 6, 7 | *not creatures* | — | — |

`move_id = {creature_id[2:0], slot[1:0]}`, so Gengar's moves are 0–3,
Lickitung's 4–7, and so on up to Caterpie's 20–23.

**IDs 6 and 7 render as nothing.** The spec says "everything that reads an ID
must treat them as empty", so `creature_name_rom` and `move_name_rom` return a
space with length 0 for them, and the HUD prints a blank name, four blank
move slots and an empty `{MON}` rather than garbage. `tb_hud_top` checks both
IDs and all four of their move slots.

### What each `game_state` shows

Straight from the spec's `game_state` table:

| `game_state` | Name | HP panels | Move menu | Message |
| --- | --- | --- | --- | --- |
| 0 | TITLE | **no** | no | title text |
| 1 | MENU | yes | **yes** | prompt |
| 2 | MESSAGE | yes | no | yes |
| 3 | WIN | yes | no | win message |
| 4 | LOSE | yes | no | lose message |

The spec lists "HP bars" for WIN and LOSE, so the info panels — which carry
the bars, the names and the numbers together — stay up for every state except
the title screen. On TITLE the panels, names, HP numbers, party dots and HP
bars are all suppressed, leaving background plus title text. `tb_hud_top`
checks each of these.

### Every HUD element, in cells and pixels

| Element | Cells (col, row) | Pixels (x, y) |
| --- | --- | --- |
| Enemy info panel | 2–19, 2–6 | 16–159, 16–55 |
| Enemy name | 3–12, 3 | 24–103, 24–31 |
| Enemy party dots | 13–18, 3 | 104–151, 24–31 |
| Enemy HP bar | 24–127, 17–22 (px) | 24–127, 17–22 |
| Enemy HP numbers | 3–9, 5 | 24–79, 40–47 |
| Player info panel | 21–38, 14–18 | 168–311, 112–151 |
| Player name | 22–31, 15 | 176–255, 120–127 |
| Player party dots | 32–37, 15 | 256–303, 120–127 |
| Player HP bar | 176–279, 113–118 (px) | 176–279, 113–118 |
| Player HP numbers | 22–28, 17 | 176–231, 136–143 |
| Text box (message + menu) | 1–38, 21–28 | 8–311, 168–231 |
| Message text (one line, 36 cols) | 2–37, 23 | 16–303, 184–191 |
| Menu cursor, slot 0 / 1 | 3 / 21, 25 | 24–31 / 168–175, 200–207 |
| Menu cursor, slot 2 / 3 | 3 / 21, 26 | 24–31 / 168–175, 208–215 |
| Menu move name, slot 0 / 1 | 5–16 / 23–34, 25 | 40–135 / 184–279, 200–207 |
| Menu move name, slot 2 / 3 | 5–16 / 23–34, 26 | 40–135 / 184–279, 208–215 |

### Space left for Person 2 and Person 3

The HUD claims **only the three rectangles** in the table at the top of this
section, and `tb_hud_demo_top` asserts over whole frames that `hud_on` is
never set outside them. Everything else is free for the background and
sprites.

The spec's own sprite positions fit without touching a HUD box:

| | Spec position | Cells | Clash with the HUD? |
| --- | --- | --- | --- |
| Enemy sprite (64x64) | x 208, y 16 | cols 26–33, rows 2–9 | none |
| Player sprite (64x64) | x 48, y 88 | cols 6–13, rows 11–18 | none |

---

## 4. Module reference

### 4.1 `btn_debounce_pulse` — one button → one pulse

Three stages, in order:

1. **Two-flip-flop synchroniser.** The button pad is asynchronous to the
   system clock, so sampling it directly would risk metastability.
2. **Integrating debounce counter.** The contact must hold the *same* value
   for `DEBOUNCE_CYCLES` clocks before we believe it. Any bounce restarts the
   count.
3. **Rising-edge one-shot.** `pulse` is high for exactly one clock when the
   debounced level goes 0→1, so holding the button gives one pulse and the
   next one needs a release first.

| Parameter | Default | Meaning |
| --- | --- | --- |
| `DEBOUNCE_CYCLES` | 1 000 000 | 10 ms at 100 MHz |
| `CNT_W` | 20 | must hold `DEBOUNCE_CYCLES − 1` |

| Port | Dir | Width | Notes |
| --- | --- | --- | --- |
| `clk` | in | 1 | system clock |
| `rst` | in | 1 | synchronous, active high |
| `btn_raw` | in | 1 | asynchronous board pad |
| `level` | out | 1 | debounced level |
| `pulse` | out | 1 | exactly one clock per press |

> **Why not reuse `FSM_Verilog/debouncer.v`?** It has no input synchroniser, a
> hard-coded time, and a 33-bit counter. It is still used by
> `FSM_Verilog/fpga_view.v` and was left completely untouched; this module has
> a different name so both coexist in one Vivado project.

### 4.2 `button_input` — the four game buttons

| Port | Dir | Width |
| --- | --- | --- |
| `clk`, `rst` | in | 1 each |
| `btn_up_raw`, `btn_down_raw`, `btn_select_raw`, `btn_back_raw` | in | 1 each |
| `btn_up`, `btn_down`, `btn_select`, `btn_back` | out | 1 each (one-clock pulses) |
| `btn_up_level` … `btn_back_level` | out | 1 each (debounced levels, for LED debug) |

**Button mapping** (BTN names are identical on Basys 3 and Nexys A7):

| Button | Signal | Function |
| --- | --- | --- |
| **BTNU** | `btn_up` | menu cursor up |
| **BTND** | `btn_down` | menu cursor down |
| **BTNC** | `btn_select` | confirm / advance the message |
| **BTNL** | `btn_back` | cancel / back |
| **BTNR** | `rst` | reset |

> `FSM_Verilog/fpga_view.v` currently uses **BTNU as reset** and BTNC as
> confirm. To free BTNU for the cursor, the integration top level should move
> reset to **BTNR**. That file was not changed.

### 4.3 `menu_nav` — the cursor register

Deliberately **not** a battle state machine; `main_fsm` still owns every game
decision. This only remembers which of the four rows the arrow is on.

| Port | Dir | Width | Notes |
| --- | --- | --- | --- |
| `btn_up/down/select/back` | in | 1 each | one-clock pulses |
| `menu_active` | in | 1 | high while `game_state == 1` |
| `menu_cursor` | out | 2 | 0–3, wraps both ways |
| `selection` | out | 4 | one-hot move request, **held as a level** |
| `select_pulse`, `back_pulse` | out | 1 each | one clock |

`selection` is shaped to drop straight onto `main_fsm`'s existing `selection`
input, so the buttons can replace the four slide switches without touching the
FSM. It is held (not pulsed) because `main_fsm` samples it as a level, and it
is cleared again as soon as the FSM leaves the menu state.

### 4.3b `cursor_from_switches` — switches → cursor

Spec v2 says the chosen slot "comes from the move switches" today, and
`main_fsm` has no `menu_cursor` output. This module is a copy of the FSM's
own priority encoder (lowest switch on wins), so the arrow drawn on screen
always points at the move the FSM would actually play. No state, no
decisions — just the one expression, verified against a copy of it for all 16
switch patterns.

| Port | Dir | Width | Meaning |
| --- | --- | --- | --- |
| `selection` | in | 4 | `main_fsm`'s `selection` input (SW[3:0]) |
| `hold_cursor` | in | 2 | shown while no switch is on |
| `menu_cursor` | out | 2 | drives the HUD arrow |
| `armed` | out | 1 | high when a switch really is on |

### 4.4 `font_rom` — the 8×8 font

**Generated** by `scripts/gen_font.py`. Edit the glyph artwork there and re-run
the script; do not hand-edit the Verilog.

- **Source and licence:** the artwork was drawn by hand for this project, as
  ASCII art in the generator script. We release it under **CC0 (public
  domain)**, so there is no third-party licence to carry.
- **Encoding:** standard ASCII `0x20`–`0x7E`, plus HUD glyphs:

| Code | Glyph | Used for |
| --- | --- | --- |
| `0x10` | ▶ solid triangle | menu cursor arrow |
| `0x11` | ● solid disc | party slot: alive |
| `0x12` | ○ hollow ring | party slot: the creature currently out |
| `0x13` | ✕ cross | party slot: fainted |
| `0x14` | – small dash | party slot: not in this team |
| `0x18`–`0x1D` | box drawing | horizontal, vertical, and the four corners |

The box-drawing strokes sit on row 3 / column 3 of the cell so adjacent cells
join into a continuous frame — that is how the panel borders are drawn, as
*characters*, costing no extra pixel logic.

| Port | Dir | Width | Notes |
| --- | --- | --- | --- |
| `clk` | in | 1 | |
| `char_code` | in | 7 | 128 glyphs |
| `row` | in | 3 | **0 = top** row of the cell |
| `row_bits` | out | 8 | **bit 7 = leftmost** pixel; registered (1 clock) |

Addressing is `{char_code, row}`, so 1024 × 8 bits. The glyph data is in an
`initial` block, which Vivado turns into ROM/BRAM init — it therefore works
**after synthesis**, not just in simulation. (`assets/font8x8.mem` is the same
data as a hex file, provided for reference and for anyone who prefers
`$readmemh`; the RTL does not depend on it.)

### 4.5 `text_buffer` — the character screen

40 × 30 = 1200 bytes, simple dual port, both ports on the system clock (no
clock-domain crossing). `addr = row * COLS + col`; since `COLS` is 40 = 32 + 8
this is two shifts and an add, not a multiplier. Powers up full of spaces via
an `initial` loop, so the screen is blank rather than random before the first
repaint.

### 4.6 `text_renderer` — the per-pixel path

A **two-stage pipeline**, because both memories have registered outputs:

| Cycle | What happens |
| --- | --- |
| 0 | `char_addr` presented to `text_buffer` |
| 1 | `char_code` comes back; it and the delayed row address go to `font_rom` |
| 2 | the font row comes back; the delayed column selects one pixel → `text_pix` |

| Port | Dir | Width | Notes |
| --- | --- | --- | --- |
| `x`, `y` | in | 9 each | logical pixel, cycle 0 |
| `char_addr` | out | 11 | to the buffer, cycle 0 |
| `char_code` | in | 8 | from the buffer, cycle 1 |
| `text_pix` | out | 1 | cycle 2 |
| `x_dly`, `y_dly` | out | 9 each | the coordinates `text_pix` belongs to |
| `in_range` | out | 1 | inside 320 × 240 |

`x_dly` / `y_dly` exist so the rest of the pipeline never has to *guess* the
latency — see §6.

### 4.7 `string_renderer` — a fixed string, no buffer

The simple Phase 1 building block: instantiate one per static label and OR the
`pix` outputs. The string is a **parameter**, so it costs no memory. Latency
is 2 clocks, matching `text_renderer` exactly.

```verilog
string_renderer #(.LEN(11), .TEXT("HELLO WORLD"), .COL0(2), .ROW0(1))
    u_hello (.clk(clk), .x(x), .y(y), .pix(p_hello), .hit(h_hello));
```

> A Verilog string literal is **right-justified** when assigned into a wider
> parameter, so character *i* sits at byte offset `LEN-1-i`. Indexing off `LEN`
> (not `MAXLEN`) is what makes this correct for any `MAXLEN >= LEN`.

### 4.8 `hp_bar` — proportional coloured fill

The design point worth explaining in the presentation:

> The fill length needs a **division**, and a divider in the per-pixel path
> would have to answer every pixel clock — far too expensive. So the division
> is done **once**, by a small shift-and-subtract divider that re-runs whenever
> `hp` or `hp_max` changes, and the answer is kept in the register `fill_w`.
> The per-pixel logic is then nothing but magnitude compares.

```
fill_w = floor( clamp(hp, hp_max) * W_INNER / hp_max )     ← 17 clocks, once

per pixel:   frame_pix = in_box && !in_inner
             fill_pix  = in_inner && (k <  fill_w)
             empty_pix = in_inner && (k >= fill_w)
```

`W_INNER` is a parameter, so `hp * W_INNER` is a *constant* multiply that
becomes shifts and adds — no DSP block.

**Colour thresholds**, also division-free (cross-multiplied instead):

| Condition | `color_sel` | Colour |
| --- | --- | --- |
| `hp == 0` | 3 | reads as empty |
| `2*hp > hp_max` | 0 | green (above 50 %) |
| `5*hp > hp_max` | 1 | yellow (above 20 %, up to 50 %) |
| otherwise | 2 | red (20 % or below) |

Edge cases handled and tested: `hp_max == 0` (never divides), `hp > hp_max`
(clamped), `hp == hp_max` (fill is exactly `W_INNER`), `hp == 0`.

| Parameter | Default | Meaning |
| --- | --- | --- |
| `X0`, `Y0` | 48, 25 | top-left, logical pixels |
| `W`, `H` | 120, 6 | total size, including the 1 px frame |
| `HP_W` | 8 | matches `main_fsm`'s `p_hp` / `e_hp` |

### 4.9 `binary_to_decimal` — double dabble

Dividing by 10 in hardware is expensive; double dabble is just shifts,
compares against 5 and adds of 3. For 8 bits → 3 BCD digits:

```
start with an empty 12-bit BCD register
repeat 8 times, taking the binary bits from the most significant down:
    add 3 to every BCD digit that is 5 or more
    shift the whole BCD register left by one
    shift the next binary bit into the bottom
```

The `for` loop is inside `always @(*)`, so the synthesiser **unrolls** it into
pure combinational logic — it is not a hardware loop and costs no clocks.
Verified exhaustively for all 256 input values in `tb_hp_numbers`.

### 4.10 `hp_numbers` — `"23/40"`

Same interface shape as the name ROMs ("give me character `idx`, and tell me
how long the whole thing is"), so `hud_composer` uses one inner loop for
everything. Leading zeros are suppressed, zero prints as `"0"`, `hp > hp_max`
is clamped, `hp_max == 0` is safe. Longest result is `"255/255"` = 7 chars.

Tested values include 0, 1, 9, 10, 23, 40, 99, 100, 255 and every real max-HP
from `FSM_Verilog/stats_rom.v`.

### 4.11 `creature_name_rom`, `move_name_rom` — generated from the CSVs

**Generated** by `scripts/gen_name_roms.py` straight out `csv_stuff/stats.csv`
and `csv_stuff/moves.csv`, so the HUD text can never drift away from the data
the rest of the team uses. Re-run the script after editing a CSV.

| | Index | Range | Longest name |
| --- | --- | --- | --- |
| `creature_name_rom` | creature id (`arg_a`, `p_id`, `e_id`) | 0–5 | `Lickitung` (9) |
| `move_name_rom` | global move id (`arg_b`) | 0–23 | `Destiny Bond` (12) |

The global move id convention is **`main_fsm`'s own**: `arg_b = {creature_id,
move_slot}`, i.e. `creature_id * 4 + slot`, which is exactly the `move_id`
column of `moves.csv`.

### 4.12 `message_rom`, `string_rom` — the message system

**Generated** by `scripts/gen_messages.py`, which holds the whole message table
in one readable place.

A message is a short list of **tokens**. A token is either a literal string
(stored once in `string_rom`) or a reference to a creature / move name. The
composer walks the token list character by character, so **no Verilog anywhere
does string concatenation**.

| `kind` | Meaning |
| --- | --- |
| 0 `KIND_END` | end of message |
| 1 `KIND_LIT` | fixed text, `str_id` selects it from `string_rom` |
| 2 `KIND_MON` | the creature named by `arg_a` → `creature_name_rom` |
| 3 `KIND_MOVE` | the move named by `arg_b` → `move_name_rom` |

`space_before` puts one space in front of the token, unless it lands at the
start of a line.

The spec fixes a message at **one line of at most 36 characters**, and the
text column is 38, so no wrapping is needed in practice. The composer keeps a
deterministic token-boundary wrap as a safety net — before starting a token it
checks whether the token still fits — but with the generator enforcing the
36-character limit it never triggers, and the tests confirm the message box's
bottom border stays intact for every `msg_id`.

#### Message ID mapping

These are **the rules spec's section 8 table**, verbatim — IDs, constant names
and English wording. Nothing here is invented, and `tb_hud_top` asserts the
exact rendered text for a sample of them.

| id | Constant | Renders as (arg_a = Gengar, arg_b = Shadow Ball) | arg_a |
| --- | --- | --- | --- |
| 0 | `MSG_NONE` | *(blank)* | — |
| 1 | `MSG_TITLE` | `Press SELECT to start` | — |
| 2 | `MSG_ENEMY_SENDS` | `Foe sends out Gengar!` | enemy |
| 3 | `MSG_PLAYER_SENDS` | `Go! Gengar!` | player |
| 4 | `MSG_MENU_PROMPT` | `What will Gengar do?` | player |
| 5 | `MSG_PLAYER_USED` | `Gengar used Shadow Ball!` | player |
| 6 | `MSG_ENEMY_USED` | `Foe Gengar used Shadow Ball!` | enemy |
| 7 | `MSG_PLAYER_MISSED` | `Gengar's attack missed!` | player |
| 8 | `MSG_ENEMY_MISSED` | `Foe Gengar's attack missed!` | enemy |
| 9 | `MSG_PLAYER_ATK_UP` | `Gengar's Attack rose!` | player |
| 10 | `MSG_ENEMY_ATK_UP` | `Foe Gengar's Attack rose!` | enemy |
| 11 | `MSG_PLAYER_ATK_MAX` | `Gengar's Attack is maxed!` | player |
| 12 | `MSG_ENEMY_ATK_MAX` | `Foe Gengar's Attack is maxed!` | enemy |
| 13 | `MSG_PLAYER_FAINTED` | `Gengar fainted!` | player |
| 14 | `MSG_ENEMY_FAINTED` | `Foe Gengar fainted!` | enemy |
| 15 | `MSG_WIN` | `You won the battle!` | — |
| 16 | `MSG_LOSE` | `You lost the battle...` | — |
| 17 | `MSG_RESTART` | `Press SELECT to play again` | — |
| 18–31 | *reserved, base game* | `...` | — |
| 32–63 | *reserved, extras* | `...` | — |

**The reserved ranges are left alone.** IDs 18–31 are reserved by the spec for
more base-game messages and 32–63 for the extras (a "super effective" message
for type advantages, say). This subsystem does not squat on any of them: all
46 render the safe `...` fallback today, and `tb_hud_top` checks every single
one. When Person 1 defines one it is two lines in `scripts/gen_messages.py`
and **nothing at all** in the renderer.

**The 36-character rule is enforced at build time.** `gen_messages.py`
computes each message's rendered length using the longest creature name
(`Lickitung`, 9) and the longest move name (`Destiny Bond`, 12) and refuses to
generate if any exceeds 36. It currently reports:

```
longest rendered message: 32 chars (limit 36) -- MSG_ENEMY_USED
```

which matches the spec's own "the longest case is 32". So a reworded message
can never silently overflow the box. Names are inserted at their true length —
`creature_name_rom` returns a length alongside each character, so trailing spaces are
trimmed exactly as the spec requires.

### 4.13 `party_indicators`, `party_from_faints`

`party_indicators` is a pure character lookup: given a slot number it returns
the glyph that slot should show. Doing it as characters costs nothing per
pixel and inherits the text colour automatically.

| Input | Width | Notes |
| --- | --- | --- |
| `alive` | `SLOTS` (6) | bit *i* = slot *i* still has HP |
| `active_slot` | 3 | which creature is out |
| `team_size` | 3 | 3–6 |
| `slot` | 3 | which indicator is being asked about |

Creature switching is visible through the spec's own messages: `MSG_ENEMY_SENDS`
(2) and `MSG_PLAYER_SENDS` (3) are the switch-in lines, and the party dots and
the names, HP bars and move menu all follow the active creature automatically —
`tb_hud_top` checks that changing `p_id` changes both the displayed name and
all four move names.

`party_from_faints` is an **adapter, not a game rule**. `main_fsm` does not
publish `alive_player` / `alive_enemy` yet — it publishes `p_faint_count` /
`e_faint_count` and sends creatures out in strict slot order, under which the
mask is implied:

```
slots 0 .. faint_count-1   fainted
slot  faint_count          currently out
slots above that           on the bench
```

Keeping that translation in its own module means that the day Person 1 does
publish a real alive vector, this adapter is **deleted** and `hud_top` is wired
straight to the FSM — nothing inside the HUD changes.

### 4.14 `hud_composer` — the painter

Passes, in order:

| Pass | Clocks | What it writes |
| --- | --- | --- |
| `P_IDLE` | — | waits for `frame_start`, takes the snapshot |
| `P_BG` | 1200 | every cell: panel frames, the `HP` labels, blanks elsewhere (this also erases the previous message, so no stale text survives) |
| `P_ENAME` / `P_PNAME` | 9 each | creature names (skipped on TITLE) |
| `P_EHPN` / `P_PHPN` | 7 each | `"cur/max"` HP numbers |
| `P_EPARTY` / `P_PPARTY` | 6 each | party dots |
| `P_MENU` | 52 | four move names in a 2 x 2 grid + the cursor arrow (MENU only) |
| `P_MSG` | ~30 | the battle message, token by token |
| **total** | **≈ 1320** | 13.2 µs at 100 MHz |

### 4.15 `hud_top` — everything together

**Layer priority**, highest first:

| | Layer | Why it is on top |
| --- | --- | --- |
| 1 | **text** — messages, names, HP numbers, move names, the cursor arrow, party dots, panel frames | must always be readable |
| 2 | **HP bars** — frame, coloured fill, empty track | graphics, under the text |
| 3 | **panel plate** — the dark fill behind each box | keeps text readable over a busy background |
| 4 | *nothing* — `hud_on` goes low | Person 2's sprites and background show through untouched |

**Colour format: RGB444 (12 bits)**, which is what the VGA connector provides
on both the Basys 3 and the Nexys A7 (a 4-bit resistor ladder per channel).
All colours are parameters:

| Parameter | Default | Used for |
| --- | --- | --- |
| `COL_TEXT` | `12'hFFF` | all characters |
| `COL_PANEL` | `12'h013` | panel plate |
| `COL_BFRAME` | `12'hFFF` | HP bar outline |
| `COL_TRACK` | `12'h333` | empty part of the bar |
| `COL_GREEN` / `COL_YELLOW` / `COL_RED` | `12'h0E4` / `12'hEE2` / `12'hE22` | bar fill |

#### Port list

| Port | Dir | Width | Source |
| --- | --- | --- | --- |
| `clk` | in | 1 | system clock |
| `rst` | in | 1 | synchronous, active high |
| `frame_start` | in | 1 | **Person 2** — start of vertical blanking |
| `p_id`, `e_id` | in | 3 each | `main_fsm` |
| `p_hp`, `p_hp_max`, `e_hp`, `e_hp_max` | in | 8 each | `main_fsm` |
| `msg_id` | in | 6 | `main_fsm` |
| `arg_a` | in | 3 | `main_fsm` — creature for the message |
| `arg_b` | in | 5 | `main_fsm` — move for the message |
| `game_state` | in | 3 | `main_fsm` (1 = `MOVE_SELECTION`) |
| `menu_cursor` | in | 2 | `menu_nav` (Person 4) |
| `alive_player`, `alive_enemy` | in | 6 each | `party_from_faints` adapter |
| `active_player`, `active_enemy` | in | 3 each | `party_from_faints` adapter |
| `team_size` | in | 3 | `main_fsm`'s `TEAM_N` (3) |
| `x`, `y` | in | 9 each | logical pixel, 0–319 / 0–239 |
| `hud_rgb` | out | 12 | RGB444, 2 clocks after `x`/`y` |
| `hud_on` | out | 1 | 1 = the HUD owns this pixel |
| `hud_x`, `hud_y` | out | 9 each | the coordinates `hud_rgb` belongs to |
| `hud_busy` | out | 1 | repaint in flight |

---

## 5. Clock and reset conventions

| | |
| --- | --- |
| Board | **Nexys 4 DDR**, per the team's `FSM_Verilog/Nexys-4-DDR-Master.xdc`. |
| Clock | **one** clock for everything: the 100 MHz board clock (`CLK100MHZ`, pin E3). No generated clocks, no clock-domain crossings. |
| Pixel rate | a **1-in-4 enable** off that clock (25 MHz), not a divided clock — this is what keeps the design single-domain. |
| Reset | **synchronous, active high**, matching `FSM_Verilog/debouncer.v`. |
| Metastability | handled only where it must be: the two-flip-flop synchroniser on each raw button pad. Everything downstream is already synchronous. |

---

## 6. Integrating with the rest of the project

### 6.1 With Person 1's FSM (`main_fsm`)

`hud_top`'s state inputs are named after `main_fsm`'s outputs, so most of it is
a straight wire-up:

```verilog
wire [2:0] p_id, e_id, p_faint_count, e_faint_count, game_state, arg_a;
wire [7:0] p_hp, e_hp, p_hp_max, e_hp_max;
wire [5:0] msg_id;
wire [4:0] arg_b;
wire [3:0] selection;
wire [1:0] menu_cursor;

// ---- buttons (Person 4) --------------------------------------------------
wire btn_up, btn_down, btn_select, btn_back;
button_input u_btns (
    .clk(CLK100MHZ), .rst(BTNR),              // NOTE: reset moved to BTNR
    .btn_up_raw(BTNU), .btn_down_raw(BTND),
    .btn_select_raw(BTNC), .btn_back_raw(BTNL),
    .btn_up(btn_up), .btn_down(btn_down),
    .btn_select(btn_select), .btn_back(btn_back),
    .btn_up_level(), .btn_down_level(),
    .btn_select_level(), .btn_back_level());

menu_nav u_nav (
    .clk(CLK100MHZ), .rst(BTNR),
    .btn_up(btn_up), .btn_down(btn_down),
    .btn_select(btn_select), .btn_back(btn_back),
    .menu_active(game_state == 3'd1),
    .menu_cursor(menu_cursor),                // → the HUD
    .selection(selection),                    // → main_fsm, replaces the switches
    .select_pulse(), .back_pulse());

// ---- the FSM (Person 1, unmodified) --------------------------------------
main_fsm game (
    .clk(CLK100MHZ), .reset(BTNR),
    .confirm(btn_select),                     // the debounced one-clock pulse
    .selection(selection),
    .state(), .moves_done(), .player_move(), .result(),
    .p_hp(p_hp), .e_hp(e_hp), .p_hp_max(p_hp_max), .e_hp_max(e_hp_max),
    .p_id(p_id), .e_id(e_id),
    .p_faint_count(p_faint_count), .e_faint_count(e_faint_count),
    .msg_id(msg_id), .arg_a(arg_a), .arg_b(arg_b),
    .game_state(game_state));

// ---- party masks, until main_fsm publishes them --------------------------
wire [5:0] alive_p, alive_e;
wire [2:0] active_p, active_e;
party_from_faints #(.TEAM_SIZE(3)) u_pp (
    .faint_count(p_faint_count), .alive(alive_p), .active_slot(active_p));
party_from_faints #(.TEAM_SIZE(3)) u_pe (
    .faint_count(e_faint_count), .alive(alive_e), .active_slot(active_e));

// ---- the HUD (Person 4) --------------------------------------------------
hud_top u_hud (
    .clk(CLK100MHZ), .rst(BTNR), .frame_start(frame_start),
    .p_id(p_id), .e_id(e_id),
    .p_hp(p_hp), .p_hp_max(p_hp_max), .e_hp(e_hp), .e_hp_max(e_hp_max),
    .msg_id(msg_id), .arg_a(arg_a), .arg_b(arg_b),
    .game_state(game_state), .menu_cursor(menu_cursor),
    .alive_player(alive_p), .alive_enemy(alive_e),
    .active_player(active_p), .active_enemy(active_e),
    .team_size(3'd3),
    .x(logical_x), .y(logical_y),
    .hud_rgb(hud_rgb), .hud_on(hud_on),
    .hud_x(hud_x), .hud_y(hud_y), .hud_busy());
```

### Things I found in the planning document that are not mine to fix

Flagging these rather than editing other people's files:

1. **`main_fsm.v` never drives `e_id`.** There is an `assign p_id = p_id_r;`
   but no `assign e_id = e_id_r;`, and the enemy `case`'s `default` branch
   assigns `p_id_r` instead of `e_id_r`. So `e_id` floats and the HUD will
   print a blank or garbled enemy name through no fault of the HUD. Person 1
   already lists this as known issue 1 in spec v2 section 10 — it just has to
   actually get fixed before integration, or the enemy panel looks broken.
2. **`csv_stuff/stats.csv` has Wobbuffet at HP 256**, but the spec says
   **255** (and 256 does not fit in the 8-bit HP the code uses — it wraps to
   0). `FSM_Verilog/stats_rom.v` already has 255, so only the CSV and the
   root `stats_rom.v` generated from it are wrong. This does not affect the
   HUD, which only reads names from the CSV, but it will affect Person 1's
   generated stats ROM.
3. **`csv_stuff/moves.csv` has the v1 move powers** (varied per creature),
   while spec v2 section 4 proposes the same 40 / 60 / 80 for everyone. The
   **names are identical in both**, so the HUD is unaffected either way —
   Person 1 just needs to decide which power set is final.
4. **HP width.** Spec v1 said HP is 9 bits; spec v2 says 8 bits "in the
   current code", which matches `main_fsm`. The HUD takes `HP_W` as a
   parameter and defaults to 8, so either choice works with no edit.

**One thing to agree with Person 1:** **reset moves from BTNU to BTNR**, so
BTNU is free for the menu cursor. That is a change in the *integration top
level*, not in `main_fsm.v`.

Three optional improvements, none of which blocks anything:

- Publishing a real `alive_player` / `alive_enemy` vector would let us delete
  `party_from_faints`.
- `main_fsm.v`'s current `localparam` list stops at `MSG_LOSE = 16`. The spec
  also defines `MSG_RESTART = 17` (`Press SELECT to play again`), which this
  subsystem already renders — the FSM just needs to emit it on the WIN/LOSE
  screens for it to appear. Spec v2 notes it is "defined but the FSM does not
  send it yet".
- Adding a real `menu_cursor[1:0]` output to `main_fsm` would let us drop
  `cursor_from_switches`. Until then that module mirrors the FSM's own
  `sel_move` priority encoder, so the on-screen arrow always points at the
  move the FSM would actually play — `tb_cursor_from_switches` checks all 16
  switch patterns against a copy of the FSM's expression.

### 6.2 With Person 2's VGA compositor

Person 2 needs to supply three things and consume three:

**Supply**

| Signal | Notes |
| --- | --- |
| `x`, `y` | logical pixel, 0–319 / 0–239. From 640×480 physical counters that is just `px[9:1]`, `py[9:1]`. |
| `frame_start` | one-clock pulse at the **first pixel of vertical blanking**. Required — see §2. |
| `clk`, `rst` | the same system clock and reset everything else uses. |

**Consume**

| Signal | Notes |
| --- | --- |
| `hud_on` | when high, use `hud_rgb`; when low, draw your own sprite/background pixel |
| `hud_rgb` | RGB444 |
| `hud_x`, `hud_y` | the coordinates `hud_rgb` belongs to — use these to *assert* alignment |

The compositor is then one line:

```verilog
wire [11:0] final_rgb = hud_on ? hud_rgb : sprite_or_background_rgb;
```

**On latency.** `hud_top` answers **2 system clocks** after the `x`/`y` it was
given. Two cases:

- **Pixel enable slower than the clock** (e.g. a 1-in-4 enable for 25 MHz from
  100 MHz, which is what `demo/vga_sync_640x480.v` does): one pixel lasts 4
  clocks, so the HUD has long since settled by the next pixel tick. **Nothing
  needs delaying.** `tb_hud_demo_top` proves this by checking
  `hud_x == lx && hud_y == ly` at the sampling instant for all 2 150 400
  visible pixels of 4 frames.
- **One pixel per clock:** either delay the other layers by 2 clocks, or drive
  `x`/`y` from a counter running 2 pixels ahead. Use `hud_x` / `hud_y` to
  assert it in simulation rather than trusting it.

If Person 2's compositor settles on a different colour packing, change only the
`COL_*` parameters of `hud_top` — no logic depends on the width.

---

## 7. Running the simulations

```bash
cd Text_HUD_Input
./scripts/run_tests.sh                 # everything
./scripts/run_tests.sh hp_bar          # just the matching testbenches
VERBOSE=1 ./scripts/run_tests.sh hud_top   # also print the character screen
```

Requires Icarus Verilog (`brew install icarus-verilog` /
`sudo apt install iverilog`). Full logs land in `Text_HUD_Input/.sim/`.

`VERBOSE=1 ./scripts/run_tests.sh hud_top` is the most useful one to look at:
it prints the whole 40×30 HUD as ASCII art for several battle states, and every
message ID as it renders.

### Test coverage

| Testbench | What it verifies |
| --- | --- |
| `tb_button_input` | reset; a clean press; a **bouncing** press; a **long** press (no repeat); release and re-press; a glitch shorter than the debounce time; all four buttons at once; reset mid-press; and that a pulse is never wider than one clock |
| `tb_cursor_from_switches` | all 16 switch patterns x 4 hold values, against a verbatim copy of `main_fsm`'s own `sel_move` expression | PASS |
| `tb_menu_nav` | reset state; up/down stepping; wrap in both directions; the one-hot `selection`; that it is held not pulsed; `back` withdrawing it; the cursor frozen outside the menu |
| `tb_text_renderer` | font orientation, row order and bit order against known glyphs; **every pixel** of a rendered screen against an independent golden model; pipeline alignment via `x_dly`/`y_dly`; blanking outside 320×240 |
| `tb_string_renderer` | the `HELLO WORLD` demo; three strings at three positions plus a single character; exact start/end cells; uppercase, lowercase, digits, `/`, `%`, `-` |
| `tb_hp_numbers` | double dabble **exhaustively over all 256 values**; `"23/40"` style output for 0, 1, 9, 10, 23, 40, 99, 100, 255 and every real max-HP; leading-zero suppression; clamping; `hp_max == 0` |
| `tb_hp_bar` | fill length against a software `floor(hp*118/hp_max)` for many values; colour thresholds **exactly** at 50 % and 20 %; zero and full HP; clamping; no division by zero; fill+empty tile the track with no overlap; a 1-pixel frame; nothing drawn outside the widget; reset |
| `tb_party_indicators` | all four glyph states; a fainted creature never shows as active; team sizes 3–6; the faint-count adapter against `main_fsm`'s slot-order rule |
| `tb_hud_top` | names, HP numbers and party dots in the right cells; the cursor arrow at **all four** 2 x 2 grid positions; move names following the active creature; **every `msg_id` 0–63** rendering inside the box, with the spec's exact wording asserted and all 46 reserved IDs falling back to `...`; the 32-character worst case fitting on one line; all five `game_state` layouts (TITLE hides the panels, only MENU shows the menu); dynamic creature/move substitution; stale digits erased; layer priority (text over bar over plate); `hud_on` low outside the screen |
| `tb_hud_demo_top` | end-to-end 100 MHz → VGA: 800×525 timing and sync polarity; one `frame_start` per frame; **the repaint fits inside vertical blanking, with the margin measured**; pixel-exact alignment over 2 150 400 pixels; the HUD claims pixels only inside its panels; a real button press moving the arrow through the whole chain |

### Results, as actually run

```
===================================================================
 EC311-Veri-Larp -- Person 4 (Text / HUD / Input) test suite
 iverilog: Icarus Verilog version 13.0 (stable) (v13_0)
===================================================================
tb_button_input        PASS
tb_menu_nav            PASS
tb_text_renderer       PASS
tb_string_renderer     PASS
tb_hp_numbers          PASS
tb_hp_bar              PASS
tb_party_indicators    PASS
tb_hud_top             PASS
tb_hud_demo_top        PASS
-------------------------------------------------------------------
 9 passed, 0 failed, 0 not selected
-------------------------------------------------------------------
```

```
verilator lint         CLEAN (no latches, comb loops, multiple drivers or incomplete cases)
```

`iverilog -g2005 -Wall` over all of `rtl/` and `demo/` together produces **no
warnings**. `run_tests.sh` also runs a Verilator lint over `hud_top`,
`hud_demo_top` and `btn_led_test_top` when Verilator is installed; it reports
no inferred latches, no combinational loops, no multiple drivers and no
incomplete case statements. (Width-expansion and unused-signal notices are
suppressed as stylistic — they come from comparing narrow signals against
32-bit integer parameters, and from spare switches and debug ports left
deliberately unconnected.)

---

## 8. Testing on the FPGA

### 8.1 The four buttons

1. In Vivado, add `rtl/btn_debounce_pulse.v`, `rtl/button_input.v` and
   `demo/btn_led_test_top.v`.
2. Set **`btn_led_test_top`** as the top module.
3. Add `demo/demo_nexys4ddr.xdc` as a constraint file and comment out its
   switch and VGA sections (this test only needs the clock, the buttons and
   the LEDs).
4. Program and check:

| What to do | What should happen |
| --- | --- |
| press BTNU once | `LED[0]` changes state **once** |
| hold BTNU down | `LED[0]` does **not** blink |
| release and press again | `LED[0]` changes back |
| hold any button | its level LED (`LED[7:4]`) lights while held |
| press BTNC repeatedly | `LED[11:8]` counts up |
| — | `LED[15]` blinks ≈1.5 Hz, proving the bitstream is live |

If an LED ever flickers on a single press, increase `DEBOUNCE_CYCLES`.

### 8.2 The standalone HUD

1. Add all of `rtl/*.v` plus `demo/hud_demo_top.v` and
   `demo/vga_sync_640x480.v`.
2. Set **`hud_demo_top`** as the top module.
3. Add `demo/demo_nexys4ddr.xdc` as a constraint file, unmodified.
4. Program, connect a monitor, press **BTNR**. You should see a sensible
   opening position: Gengar at 200/200 against Snorlax at 244/244, the menu
   showing Gengar's four moves with the arrow on `Lick`, and everything outside
   the HUD panels a flat grey-green (standing in for Person 2's layers).

**Driving the demo:** `SW[11:8]` picks the field, `SW[7:0]` is the value,
**BTNC** writes it in, and `LED[7:0]` always shows the current contents of the
selected field.

| `SW[11:8]` | Field | Value from |
| --- | --- | --- |
| 0 / 1 | player current HP / max HP | `SW[7:0]` |
| 2 / 3 | enemy current HP / max HP | `SW[7:0]` |
| 4 | message id | `SW[5:0]` |
| 5 / 6 | player / enemy creature id | `SW[2:0]` |
| 7 / 8 | message `arg_a` / `arg_b` | `SW[2:0]` / `SW[4:0]` |
| 9 / 10 | `alive_player` / `alive_enemy` mask | `SW[5:0]` |
| 11 / 12 | active player / enemy slot | `SW[2:0]` |
| 13 | team size (3–6) | `SW[2:0]` |

`SW[14:12]` selects `game_state` — 0 TITLE, 1 MENU, 2 MESSAGE, 3 WIN,
4 LOSE — so all five of the spec's screen layouts can be shown by hand.
**BTNU/BTND** move the cursor, **BTNL** is back.

Things worth demonstrating: drop player HP through 50 % and 20 % and watch the
bar change colour; set HP to 0 and see the bar empty and the numbers read
`0/200`; step `msg_id` through 1–17 and then into the reserved range to see the
`...` fallback; change the creature id and watch the 2 x 2 move menu and the
name change together; clear bits of the alive mask and watch the party dots
change; sweep `SW[14:12]` through all five `game_state` values and watch the
panels disappear on TITLE and the menu appear only on MENU.

> `btn_led_test_top` and `hud_demo_top` are **demonstration tops only**. They
> do not replace `FSM_Verilog/fpga_view.v` or any production top level.

### 8.3 Adding the files to Vivado

```
Add Sources → Add or create design sources → Add Files

Production (always):
    Text_HUD_Input/rtl/*.v

Demo tops (pick at most one as top):
    Text_HUD_Input/demo/btn_led_test_top.v
    Text_HUD_Input/demo/hud_demo_top.v
    Text_HUD_Input/demo/vga_sync_640x480.v

Constraints (for the demo tops only):
    Text_HUD_Input/demo/demo_nexys4ddr.xdc    (Add or create constraints)

Simulation only:
    Text_HUD_Input/tb/*.v     (Add or create simulation sources)
```

`demo/demo_nexys4ddr.xdc` is a trimmed copy of the pin assignments in the
team's own `FSM_Verilog/Nexys-4-DDR-Master.xdc`, holding only the pins the two
demo tops use. The master file is untouched, and the production top level
keeps using it as before.

No `$readmemh` and no memory-initialisation file is needed — the font data
lives in an `initial` block inside `font_rom.v`, which Vivado turns into
ROM/BRAM init content, so it works after synthesis and not just in simulation.
`assets/font8x8.mem` is provided for reference only.

### 8.4 Regenerating the generated files

```bash
cd Text_HUD_Input
python3 scripts/gen_font.py        # rtl/font_rom.v, assets/font8x8.mem
python3 scripts/gen_name_roms.py   # rtl/name_rom.v, rtl/move_name_rom.v
python3 scripts/gen_messages.py    # rtl/string_rom.v, rtl/message_rom.v
```

`gen_name_roms.py` reads `csv_stuff/` directly, so re-run it after any creature
or move change. The message wording lives in `gen_messages.py`.

---

## 9. Resource estimate

| | |
| --- | --- |
| `text_buffer` | 1200 × 8 bits → **1 block RAM** |
| `font_rom` | 1024 × 8 bits → **1 block RAM** (or distributed ROM) |
| `hp_bar` × 2 | one 16-bit shift-subtract divider each, plus compares |
| `creature_name_rom` / `move_name_rom` / `string_rom` / `message_rom` | small LUT case statements |
| `hud_composer` | one small FSM, a handful of counters |
| per-pixel logic | two RAM reads, one 8-to-1 mux, a few compares |

No DSP blocks, no multipliers, no dividers in the pixel path, and one clock
domain throughout.

---

## 10. Known limitations and outstanding dependencies

**Dependencies on teammates**

| Need | Owner | Status | Workaround in place |
| --- | --- | --- | --- |
| `frame_start` (start of vblank) | Person 2 | not delivered | `demo/vga_sync_640x480.v` generates it for the demo |
| A VGA compositor | Person 2 | not delivered | the demo paints a flat stand-in colour outside the HUD |
| `alive_player` / `alive_enemy` | Person 1 | not published | `party_from_faints` derives them from the faint counters |
| Agreement to move reset to BTNR | Person 1 | not agreed | the demo tops already use BTNR |

> **This branch is one commit behind `origin/main`.** It was branched from
> local `main` (`cf7a3c8`); `origin/main` has one newer commit (`d44865f`,
> "all files from the lab computer that were relevant") which adds
> `Nexys-4-DDR-Master.xdc`, `display_driver.v` and `hex_7seg.v` and reworks
> `main_fsm.v`'s reset handling. Those changes were checked against this work:
> **`main_fsm`'s port list and its `msg_id` localparam block are byte-for-byte
> identical** in both, so the interface this subsystem depends on is unaffected
> and `features_britt` can be rebased onto `origin/main` cleanly (it touches no
> shared file). Note that local `main` is missing `display_driver.v`, which
> `fpga_view.v` instantiates — pull before trying to build the production top.

**Limitations**

- **No Vivado run.** Vivado is not installed in the environment this was
  developed in, so **no synthesis, implementation, timing or bitstream results
  exist**. Everything above is simulation evidence plus a clean
  `iverilog -Wall` elaboration. Synthesis, timing closure and on-board
  validation (§8.1 and §8.2) remain to be done.
- **Board: Nexys 4 DDR, confirmed** — `origin/main` carries the team's own
  `FSM_Verilog/Nexys-4-DDR-Master.xdc`, and the demo tops use exactly the port
  names in it (`CLK100MHZ`, `SW`, `LED`, `BTNU/D/C/L/R`, `VGA_R/G/B[3:0]`,
  `VGA_HS`, `VGA_VS`), so no renaming is needed.
- **Pixel clock is 25.00 MHz, not 25.175 MHz** (a 1-in-4 enable off 100 MHz,
  0.7 % slow). Every monitor tolerates this, and it keeps the design in one
  clock domain. Use an MMCM if an exact rate is wanted.
- **Messages are one line**, as the spec requires. The composer still carries
  its token-boundary wrap logic as a safety net, but with every message
  checked at build time against the 36-character limit and a 38-column text
  area, it never triggers. `tb_hud_top` confirms the message box's bottom
  border is intact for every `msg_id` from 0 to 63.
- **Message capacity**: 6 tokens per message, literals up to 12 characters.
  The longest message currently uses 5 tokens and renders to 32 characters.
- **`hp_max` above 255 is not representable** — `main_fsm` uses 8-bit HP, and
  `FSM_Verilog/stats_rom.v` caps Wobbuffet at 255 (the root `stats_rom.v` says
  256, which would wrap to 0 in 8 bits). `HP_W` is a parameter throughout, so
  widening it is a one-line change if Person 1 ever moves to 9 bits.
- The party indicators support 3–6 creatures, but `main_fsm`'s `TEAM_N` is
  currently 3, so slots 4–6 show as unused.

---

## 11. For the presentation — one paragraph per component

**Buttons.** A mechanical button is noisy and is not synchronised to our
clock. We fix both: two flip-flops in series remove the metastability risk,
then a counter insists the button holds the same value for 10 ms before we
believe it, then a one-shot turns the clean level into a single-clock pulse.
One press, one pulse — holding the button does nothing extra.

**Font ROM.** A 1024-byte ROM holding 128 characters of 8×8 pixels. You give
it a character code and a row number, it gives you the eight pixels of that
row. We drew the font ourselves, as ASCII art in a Python script that generates
the Verilog, so there is no licence to worry about and fixing a letter means
editing a picture rather than hex.

**Character screen.** The screen is 320×240 pixels, which is exactly 40×30
cells of 8×8. We keep a 1200-byte RAM holding one character code per cell —
a text-mode video card. Drawing a pixel is then just: work out which cell it is
in, read that cell, read that row of the font, pick the bit.

**The painter.** Something has to decide what character goes in each cell.
That is a block that walks the whole screen once per frame, one character per
clock, looking up names and numbers and assembling messages as it goes. It
takes 13 µs and runs during vertical blanking, when the monitor is not looking
— so the screen is never caught half-drawn. That split is the key idea: all
the hard, irregular work happens once per frame; the per-pixel path stays
trivial.

**HP bars.** The bar length is HP divided by max HP, and a divider is too
expensive to run once per pixel. So we divide **once**, whenever HP changes,
with a small 17-clock shift-and-subtract divider, and store the answer. Each
pixel then only has to ask "is my position less than the stored length?". The
colour thresholds avoid division too, by cross-multiplying: green when
2·HP > max, yellow when 5·HP > max, red otherwise.

**Decimal numbers.** HP is binary but has to be displayed as decimal digits.
Dividing by ten is expensive, so we use **double dabble**: shift the number
left one bit at a time, and before each shift add 3 to any decimal digit that
has reached 5. After eight shifts the digits are correct. It is all shifts,
compares and small adds, and the loop is unrolled by the synthesiser into plain
combinational logic.

**Messages.** `Gengar used Shadow Ball!` cannot be built with string
operations in hardware. Instead each message is a short list of tokens — some
are fixed text in a ROM, some say "insert the creature named by `arg_a`" or
"insert the move named by `arg_b`". The painter walks that list character by
character and starts a new line when the next token would not fit. Unknown
message codes print `...` instead of garbage.

**Menu and cursor.** The four move names come from a ROM generated directly
from the team's `moves.csv`, indexed by the active creature, so they can never
disagree with the battle data. The cursor is a 2-bit register that the buttons
move up and down; it also produces the one-hot vector the battle FSM already
expects, so buttons replace the switches without changing the FSM. The HUD
*shows* the state — the FSM still *decides* everything.

**Party indicators.** Six little glyphs per side: a filled dot for a creature
that is alive, a ring for the one currently out, a cross for one that has
fainted, a dash for a slot the team does not use. They are just characters, so
they cost nothing extra to draw.

**Layering.** Text sits on top of the HP bars, which sit on top of the dark
panel plates, and anywhere the HUD does not want a pixel it says so with
`hud_on = 0` and the sprites show through. That is the whole contract with the
graphics half of the project: one colour, one "is this mine?" flag, and the
coordinates the answer belongs to so nobody has to guess the pipeline delay.
