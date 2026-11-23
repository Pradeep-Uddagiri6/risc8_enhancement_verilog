# Toggle coverage of dut_top_risc8_pipelined (from an Icarus waveform)

Top TB with +NRAND=20000; a bit counts when seen going 0->1 and 1->0.  Independent of Verilator's toggle instrumentation, and stricter: both directions are required.

| signal | bits | bits toggled both ways | missing bits |
|---|---|---|---|
| `clk` | 1 | 1 | - |
| `imm_data` | 8 | 8 | - |
| `imm_data_q` | 8 | 8 | - |
| `instruction` | 20 | 20 | - |
| `op2_sel` | 1 | 1 | - |
| `op2_sel_q` | 1 | 1 | - |
| `operand2` | 8 | 8 | - |
| `operand2_q` | 8 | 8 | - |
| `operation` | 1 | 1 | - |
| `operation_q` | 1 | 1 | - |
| `operation_q_q` | 1 | 1 | - |
| `out` | 10 | 10 | - |
| `raddr1` | 4 | 4 | - |
| `raddr1_q` | 4 | 4 | - |
| `raddr2` | 4 | 4 | - |
| `raddr2_q` | 4 | 4 | - |
| `rdata1` | 8 | 8 | - |
| `rdata1_q` | 8 | 8 | - |
| `rdata2` | 8 | 8 | - |
| `res_sel` | 2 | 2 | - |
| `res_sel_q` | 2 | 2 | - |
| `res_sel_q_q` | 2 | 2 | - |
| `result` | 10 | 10 | - |
| `result_q` | 10 | 10 | - |
| `rst` | 1 | 1 | - |
| `waddr` | 4 | 4 | - |
| `waddr_q` | 4 | 4 | - |
| `waddr_q_q` | 4 | 4 | - |
| `waddr_q_q_q` | 4 | 4 | - |
| `wdata` | 8 | 8 | - |
| `write_reg` | 1 | 0 | [0] |
| `write_reg_q` | 1 | 1 | - |
| `write_reg_q_q` | 1 | 1 | - |
| `write_reg_q_q_q` | 1 | 1 | - |

**total: 162/163 bits (99.4%)**

Holes: write_reg[0]
