# wave_top.do - waveform layout for tb_top_risc8_pipelined (called by sim_gui.do)
set T /tb_top_risc8_pipelined
set D $T/dut

add wave -noupdate -divider {stimulus}
add wave -noupdate $T/clk
add wave -noupdate $T/rst
add wave -noupdate -radix hex $T/instruction

add wave -noupdate -divider {stage 0 : decode}
add wave -noupdate -radix hex $D/dut_instr_dec_inst1/*

add wave -noupdate -divider {stage 1 : register read / operand mux}
add wave -noupdate -radix hex $D/raddr1_q
add wave -noupdate -radix hex $D/raddr2_q
add wave -noupdate -radix hex $D/imm_data_q
add wave -noupdate $D/op2_sel_q
add wave -noupdate -radix hex $D/rdata1
add wave -noupdate -radix hex $D/rdata2
add wave -noupdate -radix hex $D/operand2

add wave -noupdate -divider {stage 2 : execute (out = EX result)}
add wave -noupdate -radix hex $D/rdata1_q
add wave -noupdate -radix hex $D/operand2_q
add wave -noupdate $D/operation_q_q
add wave -noupdate -radix hex $D/res_sel_q_q
add wave -noupdate -radix hex $T/out

add wave -noupdate -divider {stage 3 : write-back}
add wave -noupdate $D/write_reg_q_q_q
add wave -noupdate -radix hex $D/waddr_q_q_q
add wave -noupdate -radix hex $D/wdata

add wave -noupdate -divider {register file}
add wave -noupdate -radix hex $D/rb1/RB

add wave -noupdate -divider {testbench checker}
add wave -noupdate -radix unsigned $T/m
add wave -noupdate -radix unsigned $T/out_err
add wave -noupdate -radix unsigned $T/wb_err
add wave -noupdate -radix unsigned $T/rf_err
add wave -noupdate -radix unsigned $T/isa_err

configure wave -signalnamewidth 1
update
