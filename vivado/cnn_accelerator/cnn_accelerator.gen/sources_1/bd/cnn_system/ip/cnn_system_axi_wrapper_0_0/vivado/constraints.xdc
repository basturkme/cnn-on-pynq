# constraints.xdc — Vivado timing constraints for PYNQ-Z1 CNN accelerator
#
# The CNN accelerator is clocked from the Zynq PS FCLK_CLK0 (set to 10 MHz
# in the block design). No external pin constraints are needed since all
# I/O is through the AXI-Lite interface to the PS.
#
# Target: XC7Z020-1CLG400 (PYNQ-Z1)
# Clock:  10 MHz via Zynq PL fabric clock (set in Vivado block design)
#
# Critical path: Q16.16 multiply (32-bit × 32-bit signed) in fixedpoint_pkg.sv
# At 10 MHz, the timing budget is 100 ns — easily met by 7-series DSP48 blocks.

# Timing constraint for PL fabric clock (FCLK_CLK0)
# This is automatically created by the Zynq PS block; uncomment if needed
# for a standalone constraint file:
# create_clock -period 100.000 -name FCLK_CLK0 [get_pins ps7/FCLK_CLK0]

# False path on the synchronous reset (driven from AXI write, multicycle safe)
# set_false_path -from [get_pins -hierarchical -filter {NAME =~ */rst_n_reg/C}]

# Optional: set maximum fanout for weight ROM inference
# set_property MAX_FANOUT 50 [get_cells -hierarchical -filter {NAME =~ *CONV_WEIGHTS*}]
