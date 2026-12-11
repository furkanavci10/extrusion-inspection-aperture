#!/bin/sh
set -eu
mkdir -p build
cmake -S . -B build/host >/dev/null
cmake --build build/host >/dev/null
build/host/command_wire data/commit-cmd.trace build/commit-cmd.mem 5
iverilog -g2005 -s inspect_commit_tb -o build/commit-pin bench/bridge_probe.v bench/inspect_commit_tb.v
vvp build/commit-pin +commit_case="${1:-1}"
