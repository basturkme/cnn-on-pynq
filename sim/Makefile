# sim/Makefile — CocoTB simulation targets for pynq-cnn
#
# Prerequisites:
#   pip install cocotb
#   sudo apt install iverilog
#
# Usage:
#   make test_neuron    — test neuron module
#   make test_conv      — test conv_layer module
#   make test_maxpool   — test maxpool module
#   make test_top       — end-to-end test (requires weight .svh files)
#   make clean          — remove simulation artifacts

SIM           ?= icarus
TOPLEVEL_LANG ?= verilog
WAVES         ?= 0  # set to 1 to enable waveform dump

RTL_DIR    := ../rtl
WEIGHT_DIR := ../rtl/weights

# Shared compile flags
COMPILE_ARGS += -g2012
COMPILE_ARGS += -I$(WEIGHT_DIR)

# Include the fixedpoint package in all compilations
FIXED_PKG := $(RTL_DIR)/fixedpoint_pkg.sv

# ============================================================================
# Per-target configuration
# ============================================================================

ifeq ($(MAKECMDGOALS),test_neuron)
    TOPLEVEL        := neuron
    MODULE          := test_neuron
    VERILOG_SOURCES := $(FIXED_PKG) \
                       $(RTL_DIR)/neuron.sv
endif

ifeq ($(MAKECMDGOALS),test_conv)
    TOPLEVEL        := conv_layer
    MODULE          := test_conv
    VERILOG_SOURCES := $(FIXED_PKG) \
                       $(RTL_DIR)/conv_layer.sv
endif

ifeq ($(MAKECMDGOALS),test_maxpool)
    TOPLEVEL        := maxpool
    MODULE          := test_maxpool
    VERILOG_SOURCES := $(FIXED_PKG) \
                       $(RTL_DIR)/maxpool.sv
endif

ifeq ($(MAKECMDGOALS),test_top)
    TOPLEVEL        := cnn_top
    MODULE          := test_top
    VERILOG_SOURCES := $(FIXED_PKG) \
                       $(RTL_DIR)/conv_layer.sv \
                       $(RTL_DIR)/maxpool.sv \
                       $(RTL_DIR)/flatten.sv \
                       $(RTL_DIR)/neuron.sv \
                       $(RTL_DIR)/fc_layer.sv \
                       $(RTL_DIR)/cnn_top.sv
endif

# Waveform generation (Icarus)
ifeq ($(WAVES),1)
    COMPILE_ARGS  += -DCOCOTB_WAVES
    SIM_ARGS      += -fst
endif

# ============================================================================
# CocoTB boilerplate
# ============================================================================

include $(shell cocotb-config --makefiles)/Makefile.sim

# ============================================================================
# Phony targets
# ============================================================================

.PHONY: test_neuron test_conv test_maxpool test_top

test_neuron: sim
test_conv:   sim
test_maxpool: sim
test_top:    sim

clean::
	rm -rf __pycache__ sim_build results.xml *.vcd *.fst *.lxt
	rm -rf cocotb_icarus* dump.*
