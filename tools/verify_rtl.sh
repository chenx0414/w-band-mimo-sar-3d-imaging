#!/bin/sh
# Run from the repository root with Icarus Verilog and Yosys on PATH.
set -eu
report=output/iq-presum
mkdir -p "$report"
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
iverilog -g2012 -Wall -s tb_iq_presum -o "$build/iq_tb" rtl/iq_presum.sv rtl/tb_iq_presum.sv
vvp "$build/iq_tb" > "$build/simulation.log"
"${YOSYS:-yosys}" -Q -T -s rtl/iq_presum.ys > "$build/synthesis.log"
shasum -a 256 rtl/iq_presum.sv rtl/tb_iq_presum.sv rtl/iq_presum.ys "$report/cells.json" >> "$build/simulation.log"
mv "$build/simulation.log" "$report/simulation.log"
cat "$report/simulation.log"
