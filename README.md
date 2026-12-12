# AXI4-Lite Manager and Subordinate in Verilog

Verilog design and testbenches for an AXI4-Lite Manager (FSM) and
Subordinate (4 registers, byte strobes, read-only register with SLVERR).
Simulated in Vivado 2025.2 (xsim).

## Files
- axil_slave.v, axil_master.v : design
- tb.sv, tb_master.sv : testbenches and protocol checkers
- fig1 to fig6 : waveforms and console output
- Project report (.docx)

## Run
Add the .v files as design sources and the .sv files as simulation
sources in Vivado, set tb_master as the top, then Run Behavioral Simulation.
Expected: all PASS lines and no ERROR lines.

## Reference
ARM AMBA AXI Protocol Specification, IHI0022 Issue L.
