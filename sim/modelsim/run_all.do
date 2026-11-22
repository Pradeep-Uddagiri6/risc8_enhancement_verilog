# -----------------------------------------------------------------------------
# run_all.do - run every testbench in sequence; each TB prints its own PASSED/FAILED line.
#   vsim -c -do "do compile.do; do run_all.do; quit -f"        (from <repo>/sim/modelsim)
# Optional before running:  set TOP_ARGS "+NRAND=20000 +SEED=3"   (shorter/other random run of the top TB)
# For a PASS/FAIL table checked against the locked baseline use `make msim` instead.
# -----------------------------------------------------------------------------
if {![info exists TOP_ARGS]} { set TOP_ARGS "" }

set TB_LIST {
  tb_arithmetic_unit tb_logic_unit tb_shift_unit tb_mux_operand2
  tb_20bit_instruction_decoder tb_register_bank tb_execution_unit tb_top_risc8_pipelined
}

foreach tb $TB_LIST {
  echo "==================== $tb"
  if {$tb eq "tb_top_risc8_pipelined"} { set args $TOP_ARGS } else { set args "" }
  eval vsim -quiet -onfinish stop $args work.$tb
  run -all
  quit -sim
}
echo "run_all.do: finished - look for *_PASSED / 'passed' / 'Pass' lines above"
