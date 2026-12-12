# AXI4-Lite Manager and Subordinate in Verilog

Verilog design and testbenches for an AXI4-Lite Manager (FSM) and
Subordinate (4 registers, byte strobes, read-only register with SLVERR).
Simulated in Vivado 2025.2.

- rtl/ : design files
- tb/  : testbenches and protocol checkers
- docs/: waveforms and report

Run: add rtl files as design sources, tb files as simulation sources,
set tb_master as top, then Run Behavioral Simulation.