# -----------------------------------------------------------------------------
# cov_run.do - ModelSim/Questa CODE COVERAGE run: compile RTL with coverage, run every testbench saving one UCDB each,
#              merge them and write an HTML + text report.   Run from <repo>/sim/modelsim:
#
#   batch : vsim -c -do "do cov_run.do; quit -f"          (about 2-5 minutes, the top TB is the long one)
#   GUI   : vsim   then at the prompt:   do cov_run.do     (then:  do cov_gui.do  to browse the result)
#
# Optional before running:   set TOP_ARGS "+NRAND=20000"   (shorter top-level run; the unit TBs stay exhaustive)
#
# Coverage types:  b branch  c condition  e expression  s statement  t toggle  f FSM  (RTL only; testbenches are not instrumented)
# Output:          cov_<tb>.ucdb (one per TB), merged.ucdb, covhtml/index.html, cov_summary.txt   (all git-ignored)
# Needs a simulator edition with code-coverage support (ModelSim SE/DE, Questa).  ModelSim-Intel FPGA *Starter* Edition
# does not include code coverage: vlog/vsim then stop with a license/feature message.
# -----------------------------------------------------------------------------
if {![file isdirectory ../../rtl]} { error "cov_run.do: run it from <repo>/sim/modelsim" }
if {![info exists TOP_ARGS]} { set TOP_ARGS "" }
set COV +cover=bcestf

if {[file exists work]} { vdel -lib work -all }
vlib work
foreach f [glob -nocomplain cov_*.ucdb merged.ucdb] { file delete $f }
file delete -force covhtml

# RTL with coverage instrumentation, testbenches without
vlog -sv -work work $COV \
  ../../rtl/dut_arithmetic_unit.sv ../../rtl/dut_logic_unit.sv ../../rtl/dut_shift_unit.sv \
  ../../rtl/dut_mux_4x1.sv ../../rtl/dut_execution_unit.sv ../../rtl/dut_mux_operand2.sv \
  ../../rtl/dut_register_bank.sv ../../rtl/dut_20bit_instruction_decoder.sv ../../rtl/dut_top_risc8_pipelined.sv
vlog -sv -work work \
  ../../tb/tb_arithmetic_unit.sv ../../tb/tb_logic_unit.sv ../../tb/tb_shift_unit.sv ../../tb/tb_mux_operand2.sv \
  ../../tb/tb_20bit_instruction_decoder.sv ../../tb/tb_register_bank.sv ../../tb/tb_execution_unit.sv \
  ../../tb/tb_top_risc8_pipelined.sv

set TB_LIST {
  tb_arithmetic_unit tb_logic_unit tb_shift_unit tb_mux_operand2
  tb_20bit_instruction_decoder tb_register_bank tb_execution_unit tb_top_risc8_pipelined
}
foreach tb $TB_LIST {
  echo "==================== $tb"
  if {$tb eq "tb_top_risc8_pipelined"} { set args $TOP_ARGS } else { set args "" }
  eval vsim -quiet -coverage -onfinish stop -voptargs=\"$COV\" $args work.$tb
  run -all
  coverage save cov_$tb.ucdb
  quit -sim
}

vcover merge -out merged.ucdb {*}[glob cov_tb_*.ucdb]
vcover report -details -output cov_summary.txt merged.ucdb
vcover report -html -htmldir covhtml -details merged.ucdb
echo "cov_run.do: done.  Browse in the GUI:  do cov_gui.do     HTML: covhtml/index.html     text: cov_summary.txt"
