#!/bin/sh
set -eu
mkdir -p build
cmake -S . -B build/host >/dev/null
cmake --build build/host >/dev/null
build/host/command_wire data/capture-commands.trace build/capture-commands.mem 7
iverilog -g2005 -s capture_connector_tb -o build/capture-link bench/bridge_probe.v bench/capture_connector_tb.v
vvp build/capture-link +capture="${1:-1}"
