#!/bin/sh
set -eu
mkdir -p build
top=${1:-field_socket}
rtl=${2:-bench/field_socket.v}
yosys -Q -q -p "read_verilog $rtl; hierarchy -check -top $top; proc; select -assert-none t:\$dlatch t:\$adlatch; synth_ice40 -top $top -json build/field.json"
cat > build/field-clocks.py <<'CLOCKS'
ctx.addClock("clk", 48)
ctx.addClock("lane_clk", 36)
CLOCKS
nextpnr-ice40 --hx8k --package ct256 --seed 121102 --json build/field.json --pcf bench/field.pcf --pre-pack build/field-clocks.py --asc build/field.asc --report build/field-timing.json >build/field-route.log 2>&1 || { cat build/field-route.log; exit 1; }
grep -E 'ICESTORM_RAM:|SB_IO:|Max frequency' build/field-route.log
test -s build/field.asc
