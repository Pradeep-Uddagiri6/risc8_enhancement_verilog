# -----------------------------------------------------------------------------
# compile.do - compile the RISC8 RTL and all testbenches into the library "work"
#
# Run from <repo>/sim/modelsim (all ModelSim artefacts stay in this folder, git-ignored):
#   GUI   : cd <repo>/sim/modelsim ; vsim            then at the prompt:   do compile.do
#   batch : cd <repo>/sim/modelsim ; vsim -c -do "do compile.do; quit -f"
# Optional: set LINT 1  before running to add vlog -lint.
# -----------------------------------------------------------------------------
if {![file isdirectory ../../rtl]} {
  error "compile.do: run it from <repo>/sim/modelsim (cannot find ../../rtl)"
}

if {[file exists work]} { vdel -lib work -all }
vlib work

set RTL [list \
  ../../rtl/dut_arithmetic_unit.sv \
  ../../rtl/dut_logic_unit.sv \
  ../../rtl/dut_shift_unit.sv \
  ../../rtl/dut_mux_4x1.sv \
  ../../rtl/dut_execution_unit.sv \
  ../../rtl/dut_mux_operand2.sv \
  ../../rtl/dut_register_bank.sv \
  ../../rtl/dut_20bit_instruction_decoder.sv \
  ../../rtl/dut_top_risc8_pipelined.sv ]

set TBS [list \
  ../../tb/tb_arithmetic_unit.sv \
  ../../tb/tb_logic_unit.sv \
  ../../tb/tb_shift_unit.sv \
  ../../tb/tb_mux_operand2.sv \
  ../../tb/tb_20bit_instruction_decoder.sv \
  ../../tb/tb_register_bank.sv \
  ../../tb/tb_execution_unit.sv \
  ../../tb/tb_top_risc8_pipelined.sv ]

set VLOG_FLAGS [list -sv -work work]
if {[info exists LINT] && $LINT} { lappend VLOG_FLAGS -lint }

eval vlog $VLOG_FLAGS $RTL $TBS
echo "compile.do: done"
