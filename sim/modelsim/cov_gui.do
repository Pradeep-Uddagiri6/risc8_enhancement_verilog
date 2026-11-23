# -----------------------------------------------------------------------------
# cov_gui.do - open the merged coverage database in the ModelSim/Questa GUI
#   from <repo>/sim/modelsim after cov_run.do:      vsim -viewcov merged.ucdb       or, inside a running GUI:   do cov_gui.do
# Then use the Coverage panels (View menu):
#   Analysis / Instance Coverage   coverage per instance, with bars (statement, branch, condition, expression, toggle)
#   Missed Coverage                every uncovered statement / branch / toggle, double-click jumps to the source line
#   Details                        the individual coverage bins of the selected item
#   Files                          per source file (best view for the per-module numbers; instances of the same module are merged)
# Source windows show green / red markers per line.  Menu: Tools > Coverage Report > HTML writes the same report as cov_run.do.
# -----------------------------------------------------------------------------
if {![file exists merged.ucdb]} { error "cov_gui.do: merged.ucdb not found - run  do cov_run.do  first" }
catch {quit -sim}
vsim -viewcov merged.ucdb
view covergroups
view coverage
