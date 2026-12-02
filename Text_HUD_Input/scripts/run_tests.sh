#!/usr/bin/env bash
#
# run_tests.sh -- runs every Person 4 testbench with Icarus Verilog.
#
# EC311-Veri-Larp, Person 4 (Text / HUD / Input).
#
# Usage:
#     ./scripts/run_tests.sh            run everything
#     ./scripts/run_tests.sh hp_bar     run only the testbenches whose name
#                                       contains "hp_bar"
#     VERBOSE=1 ./scripts/run_tests.sh  also print each testbench's full log
#                                       (the HUD tests print the character
#                                       screen as ASCII art -- worth a look)
#
# Needs iverilog.  On macOS:  brew install icarus-verilog
#                 On Ubuntu:  sudo apt install iverilog
#
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
RTL="$ROOT/rtl"
TB="$ROOT/tb"
DEMO="$ROOT/demo"
OUT="$ROOT/.sim"

FILTER="${1:-}"
VERBOSE="${VERBOSE:-0}"

IVERILOG="$(command -v iverilog || true)"
VVP="$(command -v vvp || true)"
if [ -z "$IVERILOG" ] || [ -z "$VVP" ]; then
    echo "ERROR: iverilog / vvp not found on PATH."
    echo "       macOS: brew install icarus-verilog"
    echo "       Ubuntu: sudo apt install iverilog"
    exit 127
fi

mkdir -p "$OUT"

# Each entry:  <testbench name> : <source files, space separated>
# Listing the sources explicitly (rather than globbing) documents what each
# block actually depends on.
TESTS=(
  "tb_button_input     : $TB/tb_button_input.v $RTL/button_input.v $RTL/btn_debounce_pulse.v"
  "tb_cursor_from_switches : $TB/tb_cursor_from_switches.v $RTL/cursor_from_switches.v"
  "tb_menu_nav         : $TB/tb_menu_nav.v $RTL/menu_nav.v"
  "tb_text_renderer    : $TB/tb_text_renderer.v $RTL/text_renderer.v $RTL/text_buffer.v $RTL/font_rom.v"
  "tb_string_renderer  : $TB/tb_string_renderer.v $RTL/string_renderer.v $RTL/font_rom.v"
  "tb_hp_numbers       : $TB/tb_hp_numbers.v $RTL/hp_numbers.v $RTL/binary_to_decimal.v"
  "tb_hp_bar           : $TB/tb_hp_bar.v $RTL/hp_bar.v"
  "tb_party_indicators : $TB/tb_party_indicators.v $RTL/party_indicators.v $RTL/party_from_faints.v"
  "tb_hud_top          : $TB/tb_hud_top.v $RTL/hud_top.v $RTL/hud_composer.v $RTL/text_buffer.v $RTL/text_renderer.v $RTL/font_rom.v $RTL/hp_bar.v $RTL/hp_numbers.v $RTL/binary_to_decimal.v $RTL/creature_name_rom.v $RTL/move_name_rom.v $RTL/message_rom.v $RTL/string_rom.v $RTL/party_indicators.v"
  "tb_hud_demo_top     : $TB/tb_hud_demo_top.v $DEMO/hud_demo_top.v $DEMO/vga_sync_640x480.v $RTL/hud_top.v $RTL/hud_composer.v $RTL/text_buffer.v $RTL/text_renderer.v $RTL/font_rom.v $RTL/hp_bar.v $RTL/hp_numbers.v $RTL/binary_to_decimal.v $RTL/creature_name_rom.v $RTL/move_name_rom.v $RTL/message_rom.v $RTL/string_rom.v $RTL/party_indicators.v $RTL/button_input.v $RTL/btn_debounce_pulse.v $RTL/menu_nav.v"
)

pass=0
fail=0
skipped=0
failed_names=""

echo "==================================================================="
echo " EC311-Veri-Larp -- Person 4 (Text / HUD / Input) test suite"
echo " iverilog: $($IVERILOG -V 2>&1 | head -1)"
echo "==================================================================="

for entry in "${TESTS[@]}"; do
    name="$(echo "${entry%%:*}" | xargs)"
    srcs="${entry#*:}"

    if [ -n "$FILTER" ] && [[ "$name" != *"$FILTER"* ]]; then
        skipped=$((skipped + 1))
        continue
    fi

    printf "%-22s " "$name"
    log="$OUT/$name.log"

    if ! $IVERILOG -g2005 -Wall -o "$OUT/$name.out" $srcs > "$log" 2>&1; then
        echo "COMPILE ERROR"
        sed 's/^/    /' "$log"
        fail=$((fail + 1))
        failed_names="$failed_names $name"
        continue
    fi

    # keep the compile warnings, then append the run output
    $VVP "$OUT/$name.out" >> "$log" 2>&1

    if grep -q "$name: PASS" "$log"; then
        echo "PASS"
        pass=$((pass + 1))
    else
        echo "FAIL"
        grep -E "^(FAIL|ERROR)" "$log" | head -20 | sed 's/^/    /'
        fail=$((fail + 1))
        failed_names="$failed_names $name"
    fi

    if [ "$VERBOSE" = "1" ]; then
        sed 's/^/    | /' "$log"
    fi
done

# ---------------------------------------------------------------------------
# Optional extra: a synthesis-oriented lint with Verilator, which catches
# things Icarus does not -- inferred latches, combinational loops, multiple
# drivers, incomplete case statements.  Skipped silently if Verilator is not
# installed (brew install verilator / apt install verilator).
# ---------------------------------------------------------------------------
VERILATOR="$(command -v verilator || true)"
if [ -z "$FILTER" ] && [ -n "$VERILATOR" ]; then
    echo "-------------------------------------------------------------------"
    printf "%-22s " "verilator lint"
    lintlog="$OUT/verilator_lint.log"
    : > "$lintlog"
    lint_bad=0
    for top in hud_top hud_demo_top btn_led_test_top; do
        # Suppressed on purpose, all stylistic rather than structural:
        #   WIDTHEXPAND  narrow signals compared against 32-bit integer params
        #   UNUSEDPARAM  layout/latency params kept for documentation
        #   UNUSEDSIGNAL spare switches and debug outputs
        #   UNSIGNED     "col >= COL0" is trivially true at the default COL0=0
        #   PINCONNECTEMPTY  ports left deliberately unconnected, by name
        $VERILATOR --lint-only -Wall \
            -Wno-WIDTHEXPAND -Wno-UNUSEDPARAM -Wno-UNUSEDSIGNAL \
            -Wno-UNSIGNED -Wno-PINCONNECTEMPTY \
            --top-module "$top" "$ROOT"/rtl/*.v "$ROOT"/demo/*.v \
            >> "$lintlog" 2>&1 || lint_bad=1
    done
    if [ "$lint_bad" -eq 0 ]; then
        echo "CLEAN (no latches, comb loops, multiple drivers or incomplete cases)"
    else
        echo "ISSUES"
        sed 's/^/    /' "$lintlog" | head -30
        fail=$((fail + 1))
        failed_names="$failed_names verilator-lint"
    fi
fi

echo "-------------------------------------------------------------------"
echo " $pass passed, $fail failed, $skipped not selected"
[ -n "$failed_names" ] && echo " failing:$failed_names"
echo " full logs in $OUT/"
echo "-------------------------------------------------------------------"

[ "$fail" -eq 0 ]
