# -----------------------------------------------------------------------------
# sim_gui.do - load one testbench in the GUI, add waves and run it
#
#   set TB tb_top_risc8_pipelined     ;# any tb_* name, default shown
#   set SIMARGS "+NRAND=200 +SEED=1"  ;# default for the top TB is +NRAND=200 (short waveform run)
#   do sim_gui.do
# Needs compile.do to have been run first.  The simulation is left loaded after $finish.
# -----------------------------------------------------------------------------
if {![info exists TB]} { set TB tb_top_risc8_pipelined }
if {![info exists SIMARGS]} {
  if {$TB eq "tb_top_risc8_pipelined"} { set SIMARGS "+NRAND=200" } else { set SIMARGS "" }
}

catch {quit -sim}
eval vsim -voptargs=+acc -onfinish stop $SIMARGS work.$TB

if {$TB eq "tb_top_risc8_pipelined"} {
  do wave_top.do
} else {
  add wave -r /*
}

run -all
catch {wave zoom full}
