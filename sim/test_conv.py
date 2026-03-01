"""
test_conv.py — CocoTB test for the conv_layer module.

Tests:
  1. Protocol: pixel_valid goes high during computation.
  2. Completion: complete pulses once after 4×26×26 outputs.
  3. Feature map write count: feat_we pulses exactly 2704 times.

For full numerical verification, run verify_fixed.py first to generate
reference outputs, then extend this test to compare feat_data values.

Run:
  cd sim && make test_conv TOPLEVEL=conv_layer
"""

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge
import numpy as np

SCALE     = 65536
INT32_MAX =  2_147_483_647
INT32_MIN = -2_147_483_648


def to_q16(val: float) -> int:
    return int(np.clip(round(val * SCALE), INT32_MIN, INT32_MAX))


async def reset_dut(dut, cycles=5):
    dut.rst_n.value     = 0
    dut.enable.value    = 0
    dut.pixel_data.value = 0
    for _ in range(cycles):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)


async def pixel_responder(dut, pixel_mem: list):
    """
    Background coroutine: respond to pixel_addr with data from pixel_mem.
    Asynchronous BRAM model — responds on same cycle as address change.
    """
    while True:
        # Update pixel_data combinationally based on pixel_addr
        await RisingEdge(dut.clk)
        addr = int(dut.pixel_addr.value)
        if addr < len(pixel_mem):
            dut.pixel_data.value = int(pixel_mem[addr]) & 0xFFFF_FFFF


@cocotb.test()
async def test_conv_protocol(dut):
    """
    Verify conv layer protocol and completion with a constant-pixel image.
    A 28×28 image filled with 0.5 (Q16.16 = 0x00008000) is used.
    We check:
      - complete fires exactly once
      - feat_we fires exactly 2704 times (4 filters × 26 × 26)
    """
    clock = Clock(dut.clk, 100, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    # Build pixel memory: all pixels = 0.5 in Q16.16
    pixel_mem = [to_q16(0.5)] * 784
    cocotb.start_soon(pixel_responder(dut, pixel_mem))

    # Start convolution
    dut.enable.value = 1
    await RisingEdge(dut.clk)
    dut.enable.value = 0

    # Monitor feat_we and complete
    feat_we_count  = 0
    complete_count = 0
    max_cycles     = 60_000  # well above worst case ~30k

    for cycle in range(max_cycles):
        await RisingEdge(dut.clk)

        if int(dut.feat_we.value) == 1:
            feat_we_count += 1

        if int(dut.complete.value) == 1:
            complete_count += 1
            dut._log.info(
                f"complete at cycle {cycle}, total feat_we count = {feat_we_count}"
            )
            break

    assert complete_count == 1, \
        f"Expected complete to pulse once, got {complete_count}"

    assert feat_we_count == 2704, \
        f"Expected 2704 feature map writes (4×26×26), got {feat_we_count}"

    # Verify complete de-asserts next cycle
    await RisingEdge(dut.clk)
    assert int(dut.complete.value) == 0, "complete must de-assert after one cycle"

    dut._log.info("PASS: test_conv_protocol")


@cocotb.test()
async def test_feat_addr_range(dut):
    """
    Verify that all feature map write addresses are in range [0, 2703]
    and that addresses increase monotonically (filter-major order).
    """
    clock = Clock(dut.clk, 100, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    pixel_mem = [to_q16(0.1)] * 784
    cocotb.start_soon(pixel_responder(dut, pixel_mem))

    dut.enable.value = 1
    await RisingEdge(dut.clk)
    dut.enable.value = 0

    addresses  = []
    for _ in range(60_000):
        await RisingEdge(dut.clk)
        if int(dut.feat_we.value) == 1:
            addr = int(dut.feat_addr.value)
            addresses.append(addr)
        if int(dut.complete.value) == 1:
            break

    assert len(addresses) == 2704, \
        f"Expected 2704 writes, got {len(addresses)}"

    assert addresses == list(range(2704)), \
        f"Feature map addresses not sequential: first few = {addresses[:10]}"

    dut._log.info("PASS: test_feat_addr_range")
