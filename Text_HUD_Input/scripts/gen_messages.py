#!/usr/bin/env python3
"""
gen_messages.py -- generates rtl/string_rom.v and rtl/message_rom.v

EC311-Veri-Larp, Person 4 (Text / HUD / Input).

The message IDs and the exact English wording below come from the project
rules spec, section 8 ("Message list for Person 4"), which is Person 1's
authoritative list.  The same constants appear as localparams in
FSM_Verilog/main_fsm.v.  Nothing here is invented.

    0  MSG_NONE            9  MSG_PLAYER_ATK_UP
    1  MSG_TITLE          10  MSG_ENEMY_ATK_UP
    2  MSG_ENEMY_SENDS    11  MSG_PLAYER_ATK_MAX
    3  MSG_PLAYER_SENDS   12  MSG_ENEMY_ATK_MAX
    4  MSG_MENU_PROMPT    13  MSG_PLAYER_FAINTED
    5  MSG_PLAYER_USED    14  MSG_ENEMY_FAINTED
    6  MSG_ENEMY_USED     15  MSG_WIN
    7  MSG_PLAYER_MISSED  16  MSG_LOSE
    8  MSG_ENEMY_MISSED   17  MSG_RESTART

IDs 18..31 are RESERVED by the spec for more base-game messages and 32..63
for the extras (for example a "super effective" message for type advantages).
This generator must NOT squat on them: every unlisted id renders the safe
fallback, so when Person 1 defines one it is a two-line change here and
nothing at all in the renderer.

The spec also fixes the shape of a message: ASCII, ONE line, at most 36
characters once the names are substituted (longest real case 32), with
trailing spaces trimmed off names.  check_lengths() below enforces that at
generation time using the longest creature name and the longest move name, so
a reworded message can never silently overflow the message box.

How a message becomes hardware
------------------------------
Each message is a short list of TOKENS.  A token is either a literal string
(stored once in string_rom) or a reference to a creature name / move name
(looked up live from name_rom / move_name_rom using main_fsm's arg_a / arg_b).
hud_composer walks the token list character by character and writes the result
into the text buffer, wrapping onto a new line at token boundaries.  That is
why no Verilog here has to do any string concatenation.

Template syntax: {mon} inserts the creature named by arg_a, {move} inserts the
move named by arg_b.  Consecutive plain words are merged into one literal token
while they fit in MAX_STR characters, which keeps the token count low and makes
line breaks fall in sensible places.
"""

import os

MAX_STR    = 12     # longest literal string, in characters
MAX_TOKENS = 6      # longest token list

MON, MOVE = "{mon}", "{move}"

# ---------------------------------------------------------------- messages --
# id : (symbolic name, template)
MESSAGES = {
     0: ("MSG_NONE",            ""),
     1: ("MSG_TITLE",           "Press SELECT to start"),
     2: ("MSG_ENEMY_SENDS",     "Foe sends out {mon}!"),
     3: ("MSG_PLAYER_SENDS",    "Go! {mon}!"),
     4: ("MSG_MENU_PROMPT",     "What will {mon} do?"),
     5: ("MSG_PLAYER_USED",     "{mon} used {move}!"),
     6: ("MSG_ENEMY_USED",      "Foe {mon} used {move}!"),
     7: ("MSG_PLAYER_MISSED",   "{mon}'s attack missed!"),
     8: ("MSG_ENEMY_MISSED",    "Foe {mon}'s attack missed!"),
     9: ("MSG_PLAYER_ATK_UP",   "{mon}'s Attack rose!"),
    10: ("MSG_ENEMY_ATK_UP",    "Foe {mon}'s Attack rose!"),
    11: ("MSG_PLAYER_ATK_MAX",  "{mon}'s Attack is maxed!"),
    12: ("MSG_ENEMY_ATK_MAX",   "Foe {mon}'s Attack is maxed!"),
    13: ("MSG_PLAYER_FAINTED",  "{mon} fainted!"),
    14: ("MSG_ENEMY_FAINTED",   "Foe {mon} fainted!"),
    15: ("MSG_WIN",             "You won the battle!"),
    16: ("MSG_LOSE",            "You lost the battle..."),
    17: ("MSG_RESTART",         "Press SELECT to play again"),
}

# the spec's limit, checked at generation time
MAX_LINE   = 36
LONGEST_MON  = 9     # "Lickitung" / "Wobbuffet", from csv_stuff/stats.csv
LONGEST_MOVE = 12    # "Destiny Bond" / "Struggle Bug", from csv_stuff/moves.csv

DEFAULT_TEMPLATE = "..."        # any unknown msg_id renders this

KIND_END, KIND_LIT, KIND_MON, KIND_MOVE = 0, 1, 2, 3


def tokenize(template):
    """template -> [(kind, space_before, literal_or_None)]"""
    words = template.split()
    out = []
    for w_i, word in enumerate(words):
        # split the word into literal runs and {mon}/{move} markers
        parts, buf, i = [], "", 0
        while i < len(word):
            if word.startswith(MON, i):
                if buf:
                    parts.append(("LIT", buf)); buf = ""
                parts.append(("MON", None)); i += len(MON)
            elif word.startswith(MOVE, i):
                if buf:
                    parts.append(("LIT", buf)); buf = ""
                parts.append(("MOVE", None)); i += len(MOVE)
            else:
                buf += word[i]; i += 1
        if buf:
            parts.append(("LIT", buf))

        for p_i, (kind, text) in enumerate(parts):
            space = 1 if (w_i > 0 and p_i == 0) else 0
            # merge this plain word into the previous literal token when the
            # result still fits -- fewer tokens, better line breaks
            if (kind == "LIT" and space == 1 and out
                    and out[-1][0] == "LIT"
                    and len(out[-1][2]) + 1 + len(text) <= MAX_STR):
                out[-1] = ("LIT", out[-1][1], out[-1][2] + " " + text)
                continue
            out.append((kind, space, text))
    return out


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    root = os.path.dirname(here)
    rtl = os.path.join(root, "rtl")
    os.makedirs(rtl, exist_ok=True)

    # ---- tokenize everything, collecting the literal strings -------------
    strings = [""]                       # string id 0 is always the empty one
    tokenized = {}

    def str_id(text):
        if text not in strings:
            strings.append(text)
        return strings.index(text)

    all_ids = sorted(MESSAGES) + ["default"]
    for mid in all_ids:
        tpl = DEFAULT_TEMPLATE if mid == "default" else MESSAGES[mid][1]
        toks = tokenize(tpl)
        assert len(toks) <= MAX_TOKENS, ("too many tokens", mid, toks)
        resolved = []
        for kind, space, text in toks:
            if kind == "LIT":
                assert len(text) <= MAX_STR, ("literal too long", text)
                resolved.append((KIND_LIT, space, str_id(text)))
            elif kind == "MON":
                resolved.append((KIND_MON, space, 0))
            else:
                resolved.append((KIND_MOVE, space, 0))
        tokenized[mid] = resolved

    assert len(strings) <= 32, ("too many literals for a 5-bit id", len(strings))
    maxlen = max(len(s) for s in strings)

    # ---- the spec's "one line, at most 36 characters" rule ---------------
    # Rendered length with the worst-case names substituted, computed exactly
    # the way hud_composer lays the characters out.
    def rendered_len(toks):
        n = 0
        for kind, space, sid in toks:
            if space and n > 0:
                n += 1
            if kind == KIND_LIT:
                n += len(strings[sid])
            elif kind == KIND_MON:
                n += LONGEST_MON
            else:
                n += LONGEST_MOVE
        return n

    worst_id, worst = None, 0
    for mid in all_ids:
        n = rendered_len(tokenized[mid])
        assert n <= MAX_LINE, (
            "message %s renders to %d characters, over the spec's %d-character "
            "limit" % (mid, n, MAX_LINE))
        if n > worst:
            worst_id, worst = mid, n
    name = MESSAGES[worst_id][0] if worst_id in MESSAGES else "default"
    print("longest rendered message: %d chars (limit %d) -- %s"
          % (worst, MAX_LINE, name))

    print("literal strings: %d (longest %d chars), max tokens %d"
          % (len(strings), maxlen,
             max(len(t) for t in tokenized.values())))

    # ------------------------------------------------------- string_rom.v --
    path = os.path.join(rtl, "string_rom.v")
    with open(path, "w") as f:
        f.write("""`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: string_rom
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// GENERATED FILE -- produced by Text_HUD_Input/scripts/gen_messages.py.
// Edit the message table in that script and re-run it; do not hand-edit.
//
// Every fixed piece of English text used by the battle messages, stored once
// and shared between messages.  Returns one character at a time plus the
// length of the string, exactly like name_rom / move_name_rom, so
// hud_composer can treat all three the same way.
//
// Purely combinational, and read only by the composer (never per pixel).
//////////////////////////////////////////////////////////////////////////////////

module string_rom(
    input      [4:0] id,       // literal string id
    input      [3:0] idx,      // character index
    output reg [7:0] ch,       // ASCII (space past the end)
    output reg [3:0] len       // length in characters
    );

    localparam MAX_LEN = %d;

    always @(*) begin
        ch  = 8'h20;
        len = 4'd0;
        case (id)
""" % maxlen)
        for i, s in enumerate(strings):
            f.write("            5'd%-2d: begin len = 4'd%d; case (idx)\n"
                    % (i, len(s)))
            for j, c in enumerate(s):
                f.write("                4'd%-2d: ch = 8'h%02X;\n" % (j, ord(c)))
            f.write("                default: ch = 8'h20;\n")
            f.write("            endcase end   // \"%s\"\n" % s)
        f.write("""            default: begin ch = 8'h20; len = 4'd0; end
        endcase
    end

endmodule
""")
    print("wrote rtl/string_rom.v")

    # ------------------------------------------------------ message_rom.v --
    path = os.path.join(rtl, "message_rom.v")
    with open(path, "w") as f:
        f.write("""`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: message_rom
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// GENERATED FILE -- produced by Text_HUD_Input/scripts/gen_messages.py.
// Edit the message table in that script and re-run it; do not hand-edit.
//
// Turns main_fsm's msg_id into a short list of TOKENS.  hud_composer asks for
// token 0, 1, 2 ... in turn and stops when it gets KIND_END, so a message is
// assembled one character at a time with no string operations in hardware.
//
//   kind = 0 KIND_END   end of message
//        = 1 KIND_LIT   fixed text, str_id selects it out of string_rom
//        = 2 KIND_MON   the creature named by main_fsm's arg_a  (name_rom)
//        = 3 KIND_MOVE  the move named by main_fsm's arg_b      (move_name_rom)
//
//   space_before = 1  put a single space in front of this token, unless it
//                     lands at the start of a line
//
// Message IDs come from the localparam block in FSM_Verilog/main_fsm.v.
// IDs 17/18 are provisional creature-switch messages (see the generator
// script).  Every unlisted msg_id -- the whole rest of the 6-bit space --
// safely renders "...".
//////////////////////////////////////////////////////////////////////////////////

module message_rom(
    input      [5:0] msg_id,
    input      [2:0] tok_idx,         // which token, 0 first
    output reg [1:0] kind,
    output reg       space_before,
    output reg [4:0] str_id
    );

    localparam [1:0] KIND_END  = 2'd0,
                     KIND_LIT  = 2'd1,
                     KIND_MON  = 2'd2,
                     KIND_MOVE = 2'd3;

    localparam MAX_TOKENS = %d;

    always @(*) begin
        kind         = KIND_END;
        space_before = 1'b0;
        str_id       = 5'd0;
        case (msg_id)
""" % MAX_TOKENS)

        kindname = {KIND_LIT: "KIND_LIT", KIND_MON: "KIND_MON",
                    KIND_MOVE: "KIND_MOVE"}

        def emit_case(label, toks, comment):
            f.write("            %s begin case (tok_idx)   // %s\n"
                    % (label, comment))
            for t_i, (k, sp, sid) in enumerate(toks):
                extra = ""
                if k == KIND_LIT:
                    extra = '  // "%s"' % strings[sid]
                f.write("                3'd%d: begin kind = %-9s; "
                        "space_before = 1'b%d; str_id = 5'd%-2d; end%s\n"
                        % (t_i, kindname[k], sp, sid, extra))
            f.write("                default: kind = KIND_END;\n")
            f.write("            endcase end\n")

        for mid in sorted(MESSAGES):
            name, tpl = MESSAGES[mid]
            emit_case("6'd%-2d:" % mid, tokenized[mid],
                      "%s : %s" % (name, tpl if tpl else "(blank)"))
        emit_case("default:", tokenized["default"],
                  "unknown msg_id -> safe fallback")

        f.write("""        endcase
    end

endmodule
""")
    print("wrote rtl/message_rom.v")


if __name__ == "__main__":
    main()
