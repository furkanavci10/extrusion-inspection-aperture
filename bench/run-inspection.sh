#!/bin/sh
set -eu
mkdir -p build
iverilog -g2005 -s continuous_inspection_tb -o build/inspection bench/continuous_inspection_tb.v
vvp build/inspection +inspection="${1:-1}"
