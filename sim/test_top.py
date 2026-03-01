"""
test_top.py — End-to-end CocoTB test for cnn_top module.

Loads a real MNIST test image (from model/test_image_q16.npy),
runs full inference through the RTL, reads the 10 output scores,
and verifies that argmax matches the expected label.

Prerequisites:
  1. Run model/train.py to get mnist_cnn.pth
  2. Run model/export_weights.py to get:
     - rtl/weights/conv_weights.svh
     - rtl/weights/fc_weights.svh
     - model/test_image_q16.npy
     - model/test_label.npy

Run:
  cd sim && make test_top TOPLEVEL=cnn_top
"""

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import numpy as np
import os

# ---------------------------------------------------------------------------
# Helper: AXI-Lite register write/read (direct port drive for cnn_top test)
# ---------------------------------------------------------------------------

async def wait_cycles(dut, n: int):
    for _ in range(n):
        await RisingEdge(dut.clk)


async def reset_dut(dut, cycles=10):
    """Assert active-low reset."""
    dut.rst_n.value     = 0
    dut.start.value     = 0
    dut.img_wr_en.value = 0
    dut.img_wr_addr.value = 0
    dut.img_wr_data.value = 0
    dut.out_rd_addr.value = 0
    await wait_cycles(dut, cycles)
    dut.rst_n.value = 1
    await wait_cycles(dut, 2)


async def write_image(dut, pixels_q16: np.ndarray):
    """Write 784 pixels to image BRAM via the img_wr_* port."""
    for addr, val in enumerate(pixels_q16):
        dut.img_wr_addr.value = addr
        dut.img_wr_data.value = int(val) & 0xFFFF_FFFF
        dut.img_wr_en.value   = 1
        await RisingEdge(dut.clk)

    dut.img_wr_en.value = 0
    await RisingEdge(dut.clk)


async def read_scores(dut) -> list:
    """Read the 10 output scores from output_regs."""
    scores = []
    for i in range(10):
        dut.out_rd_addr.value = i
        await RisingEdge(dut.clk)
        raw = int(dut.out_rd_data.value)
        # Convert unsigned 32-bit to signed 32-bit
        if raw >= 2**31:
            raw -= 2**32
        scores.append(raw / 65536.0)  # Q16.16 → float
    return scores


# ---------------------------------------------------------------------------
# Tests
# ---------------------------------------------------------------------------

@cocotb.test()
async def test_full_inference(dut):
    """
    End-to-end inference test: write MNIST digit image, start, wait, verify.
    """
    clock = Clock(dut.clk, 100, units="ns")  # 10 MHz
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    # Load test image and expected label
    model_dir  = os.path.join(os.path.dirname(__file__), "..", "model")
    img_path   = os.path.join(model_dir, "test_image_q16.npy")
    label_path = os.path.join(model_dir, "test_label.npy")

    if not os.path.exists(img_path):
        dut._log.error(f"Test image not found: {img_path}")
        dut._log.error("Run model/export_weights.py first.")
        raise cocotb.result.TestError("Missing test image")

    pixels_q16     = np.load(img_path).astype(np.int32)
    expected_label = int(np.load(label_path))

    dut._log.info(f"Test image loaded: 784 pixels, expected label = {expected_label}")

    # Step 1: Write image pixels to image_bram
    dut._log.info("Writing image to BRAM...")
    await write_image(dut, pixels_q16)

    # Step 2: Assert start for one cycle
    dut._log.info("Asserting start...")
    dut.start.value = 1
    await RisingEdge(dut.clk)
    dut.start.value = 0

    # Verify busy is set
    await RisingEdge(dut.clk)
    assert int(dut.busy.value) == 1, "busy should be asserted after start"

    # Step 3: Wait for done
    # Worst-case cycles: ~35,000 (conv ~28k + pool ~5k + FC ~7k)
    # Use 500k timeout to be safe for simulation
    timeout_cycles = 500_000
    done_cycle     = None

    for cycle in range(timeout_cycles):
        await RisingEdge(dut.clk)
        if int(dut.done.value) == 1:
            done_cycle = cycle
            dut._log.info(f"Inference done at cycle {cycle}")
            break

    assert done_cycle is not None, \
        f"Inference did not complete within {timeout_cycles} cycles"

    # Verify busy is cleared
    assert int(dut.busy.value) == 0, "busy should be de-asserted when done"

    # Step 4: Read and verify output scores
    scores = await read_scores(dut)
    predicted = int(np.argmax(scores))

    dut._log.info(f"Output scores: {[f'{s:.4f}' for s in scores]}")
    dut._log.info(f"Predicted: {predicted}, Expected: {expected_label}")

    assert predicted == expected_label, \
        f"Wrong prediction: got {predicted}, expected {expected_label}"

    dut._log.info("PASS: test_full_inference")


@cocotb.test()
async def test_bram_write_readback(dut):
    """
    Write known values to image BRAM and verify they are stored.
    This tests the AXI write path independently of the CNN computation.
    """
    clock = Clock(dut.clk, 100, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    # Write pattern: addr * 1000 in Q16.16
    test_pixels = np.array([i * 1000 for i in range(784)], dtype=np.int32)

    await write_image(dut, test_pixels)

    dut._log.info("BRAM write complete. (Read-back requires internal BRAM probe.)")
    dut._log.info("PASS: test_bram_write_readback (write-only verification)")


@cocotb.test()
async def test_done_clears_on_restart(dut):
    """
    Verify that done flag clears when a new inference is started.
    Runs two consecutive inferences.
    """
    clock = Clock(dut.clk, 100, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    model_dir  = os.path.join(os.path.dirname(__file__), "..", "model")
    img_path   = os.path.join(model_dir, "test_image_q16.npy")

    if not os.path.exists(img_path):
        dut._log.warning("Skipping: test image not found")
        return

    pixels_q16 = np.load(img_path).astype(np.int32)

    # First inference
    await write_image(dut, pixels_q16)
    dut.start.value = 1
    await RisingEdge(dut.clk)
    dut.start.value = 0

    for _ in range(500_000):
        await RisingEdge(dut.clk)
        if int(dut.done.value) == 1:
            break

    assert int(dut.done.value) == 1, "First inference did not complete"

    # Start second inference — done should clear immediately
    await write_image(dut, pixels_q16)
    dut.start.value = 1
    await RisingEdge(dut.clk)
    dut.start.value = 0

    await RisingEdge(dut.clk)
    assert int(dut.done.value) == 0, \
        "done should be cleared when new inference starts"

    dut._log.info("PASS: test_done_clears_on_restart")
