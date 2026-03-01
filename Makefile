# Makefile — pynq-cnn top-level build and test orchestration
#
# Prerequisites:
#   Python 3.8+, PyTorch, torchvision, numpy, cocotb, iverilog
#
# Typical workflow:
#   make train          — train the CNN model
#   make export         — export Q16.16 weights to rtl/weights/
#   make verify         — verify Q16.16 accuracy (500 samples)
#   make verify_full    — verify Q16.16 accuracy (10000 samples)
#   make test_neuron    — simulate neuron module
#   make test_conv      — simulate conv_layer module
#   make test_maxpool   — simulate maxpool module
#   make test_top       — simulate full CNN (end-to-end)
#   make sim_all        — run all simulations in order
#   make clean          — remove generated files

PYTHON   ?= python3
MODEL_DIR := model
SIM_DIR  := sim

# ============================================================================
# Stage 1: Model training and weight export
# ============================================================================

.PHONY: train
train:
	@echo "=== Training CNN on MNIST ==="
	cd $(MODEL_DIR) && $(PYTHON) train.py

.PHONY: export
export: $(MODEL_DIR)/mnist_cnn.pth
	@echo "=== Exporting Q16.16 weights ==="
	cd $(MODEL_DIR) && $(PYTHON) export_weights.py

$(MODEL_DIR)/mnist_cnn.pth:
	$(MAKE) train

rtl/weights/conv_weights.svh rtl/weights/fc_weights.svh: $(MODEL_DIR)/mnist_cnn.pth
	$(MAKE) export

.PHONY: verify
verify: $(MODEL_DIR)/mnist_cnn.pth
	@echo "=== Verifying Q16.16 accuracy (500 samples) ==="
	cd $(MODEL_DIR) && $(PYTHON) verify_fixed.py --samples 500

.PHONY: verify_full
verify_full: $(MODEL_DIR)/mnist_cnn.pth
	@echo "=== Verifying Q16.16 accuracy (10000 samples) ==="
	cd $(MODEL_DIR) && $(PYTHON) verify_fixed.py --samples 10000

# ============================================================================
# Stage 2: Simulation (CocoTB + Icarus Verilog)
# ============================================================================

.PHONY: test_neuron
test_neuron: rtl/weights/conv_weights.svh rtl/weights/fc_weights.svh
	@echo "=== Simulating: neuron ==="
	$(MAKE) -C $(SIM_DIR) test_neuron

.PHONY: test_conv
test_conv: rtl/weights/conv_weights.svh rtl/weights/fc_weights.svh
	@echo "=== Simulating: conv_layer ==="
	$(MAKE) -C $(SIM_DIR) test_conv

.PHONY: test_maxpool
test_maxpool:
	@echo "=== Simulating: maxpool ==="
	$(MAKE) -C $(SIM_DIR) test_maxpool

.PHONY: test_top
test_top: rtl/weights/conv_weights.svh rtl/weights/fc_weights.svh \
          $(MODEL_DIR)/test_image_q16.npy
	@echo "=== Simulating: cnn_top (end-to-end) ==="
	$(MAKE) -C $(SIM_DIR) test_top

$(MODEL_DIR)/test_image_q16.npy: $(MODEL_DIR)/mnist_cnn.pth
	$(MAKE) export

.PHONY: sim_all
sim_all:
	@echo "=== Running all simulations in order ==="
	$(MAKE) test_neuron
	$(MAKE) test_conv
	$(MAKE) test_maxpool
	$(MAKE) test_top
	@echo "=== All simulations passed ==="

# ============================================================================
# Utilities
# ============================================================================

.PHONY: clean
clean:
	$(MAKE) -C $(SIM_DIR) clean
	rm -f rtl/weights/conv_weights.svh
	rm -f rtl/weights/fc_weights.svh
	rm -f model/test_image_q16.npy
	rm -f model/test_label.npy

.PHONY: clean_model
clean_model:
	rm -f model/mnist_cnn.pth
	rm -rf model/data

.PHONY: help
help:
	@echo "pynq-cnn — MNIST CNN Accelerator for PYNQ-Z1"
	@echo ""
	@echo "Targets:"
	@echo "  train        Train PyTorch CNN (output: model/mnist_cnn.pth)"
	@echo "  export       Export Q16.16 weights (output: rtl/weights/*.svh)"
	@echo "  verify       Quick Q16.16 accuracy check (500 samples)"
	@echo "  verify_full  Full Q16.16 accuracy check (10k samples)"
	@echo "  test_neuron  CocoTB test: neuron module"
	@echo "  test_conv    CocoTB test: conv_layer module"
	@echo "  test_maxpool CocoTB test: maxpool module"
	@echo "  test_top     CocoTB test: full CNN (end-to-end)"
	@echo "  sim_all      Run all simulations in order"
	@echo "  clean        Remove generated weight files and sim artifacts"
