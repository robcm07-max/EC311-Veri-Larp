#!/usr/bin/env python3
"""
gen_name_roms.py -- generates rtl/name_rom.v and rtl/move_name_rom.v
straight out of csv_stuff/stats.csv and csv_stuff/moves.csv, so the HUD text
can never drift away from the data the rest of the team uses.

EC311-Veri-Larp, Person 4 (Text / HUD / Input).

Index conventions (taken from FSM_Verilog/main_fsm.v, do not change them here):
  creature id  : 3 bits, 0..5         -- main_fsm arg_a / p_id / e_id
  global move id: 5 bits, 0..23       -- main_fsm arg_b = {creature_id, move_slot}
                                         i.e. move id = creature_id*4 + slot

Module names follow the ROM contract the rules spec sets out for Persons 1, 3
and 4:  creature_name_rom[creature_id] and move_name_rom[move_id].

IDs 6 and 7 are NOT creatures, and move ids 24..31 are theirs, so the spec
says everything that reads an ID must treat them as empty.  Both ROMs return
a space with length 0 for those, which renders as nothing at all.
"""

import csv
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)            # Text_HUD_Input
REPO = os.path.dirname(ROOT)
CSV = os.path.join(REPO, "csv_stuff")
RTL = os.path.join(ROOT, "rtl")


def emit_rom(path, module, id_width, idx_width, max_len, names, id_label):
    n_ids = 1 << id_width
    with open(path, "w") as f:
        f.write("""`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Module Name: %s
// Project Name: EC311-Veri-Larp  (Person 4 -- Text / HUD / Input)
//
// GENERATED FILE -- produced by Text_HUD_Input/scripts/gen_name_roms.py from
// csv_stuff/.  Re-run the script after editing the CSVs; do not hand-edit.
//
// Returns one ASCII character of a %s at a time, plus the length of
// that name so the HUD text composer knows where the word ends.
//
// Purely combinational: it is a small LUT, read once per character by the
// composer FSM (never in the per-pixel path).
//////////////////////////////////////////////////////////////////////////////////

module %s(
    input      [%d:0] id,      // %s
    input      [%d:0] idx,     // character index, 0 = first letter
    output reg [7:0]  ch,      // ASCII character ('  ' past the end of the name)
    output reg [%d:0] len      // number of characters in this name
    );

    localparam MAX_LEN = %d;

    always @(*) begin
        ch  = 8'h20;                 // space = safe default
        len = %d'd0;
        case (id)
""" % (module, id_label, module,
       id_width - 1, id_label,
       idx_width - 1,
       idx_width - 1,
       max_len,
       idx_width))
        for i in range(n_ids):
            name = names.get(i)
            if name is None:
                continue
            f.write("            %d'd%d: begin len = %d'd%d; case (idx)\n"
                    % (id_width, i, idx_width, len(name)))
            for j, c in enumerate(name):
                f.write("                %d'd%d: ch = 8'h%02X;  // '%s'\n"
                        % (idx_width, j, ord(c), c))
            f.write("                default: ch = 8'h20;\n")
            f.write("            endcase end   // \"%s\"\n" % name)
        f.write("""            default: begin ch = 8'h20; len = %d'd0; end
        endcase
    end

endmodule
""" % idx_width)
    print("wrote", os.path.relpath(path, REPO))


def main():
    # ---- creature names -------------------------------------------------
    creatures = {}
    with open(os.path.join(CSV, "stats.csv")) as f:
        for r in csv.DictReader(f):
            creatures[int(r["id"])] = r["name"].strip()
    cmax = max(len(n) for n in creatures.values())

    # ---- move names -----------------------------------------------------
    moves = {}
    with open(os.path.join(CSV, "moves.csv")) as f:
        for r in csv.DictReader(f):
            moves[int(r["move_id"])] = r["name"].strip()
    mmax = max(len(n) for n in moves.values())

    print("longest creature name = %d, longest move name = %d" % (cmax, mmax))

    emit_rom(os.path.join(RTL, "creature_name_rom.v"), "creature_name_rom",
             id_width=3, idx_width=4, max_len=cmax,
             names=creatures, id_label="creature id 0..5")

    emit_rom(os.path.join(RTL, "move_name_rom.v"), "move_name_rom",
             id_width=5, idx_width=4, max_len=mmax,
             names=moves, id_label="global move id 0..23 = creature*4 + slot")


if __name__ == "__main__":
    main()
