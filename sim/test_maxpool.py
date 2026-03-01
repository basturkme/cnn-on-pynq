"""
test_maxpool.py — CocoTB test for the maxpool module.

Tests:
  1. Pool write count: pool_we fires exactly 676 times (4×13×13).
  2. Completion: complete pulses once.
  3. Max selection: given a known feature map, verify output values.

The feature map BRAM is modeled as a Python dict with 1-cycle read latency
(synchronous read model to match featmap_bram behavior).

Run:
  cd sim && make test_maxpool TOPLEVEL=maxpool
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
    dut.rst_n.value        = 0
    dut.enable.value       = 0
    dut.feat_in_data.value = 0
    for _ in range(cycles):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)


async def featmap_bram_model(dut, feat_mem: list):
    """
    Synchronous BRAM read model with 1-cycle latency.
    When feat_in_valid is high, sample the address and return data next cycle.
    """
    latched_addr = 0
    while True:
        await RisingEdge(dut.clk)
        # Present latched data (registered read)
        if latched_addr < len(feat_mem):
            dut.feat_in_data.value = int(feat_mem[latched_addr]) & 0xFFFF_FFFF

        # Latch new address if valid
        if int(dut.feat_in_valid.value) == 1:
            latched_addr = int(dut.feat_in_addr.value)


def build_ramp_featmap():
    """
    Build a 4×26×26 feature map where each value = filter*676 + row*26 + col.
    After 2×2 max pooling, the output for position (f, r, c) should be:
      max of featmap[f, 2r:2r+2, 2c:2c+2]
      = f*676 + (2r+1)*26 + (2c+1)   (bottom-right of each 2×2 window is largest)
    """
    feat = []
    for f in range(4):
        for r in range(26):
            for c in range(26):
                feat.append(to_q16(float(f * 676 + r * 26 + c) / 1000.0))
    return feat  # length = 2704


def expected_maxpool(feat_mem: list) -> list:
    """Python reference: compute expected pool output from feat_mem."""
    result = []
    for f in range(4):
        for pr in range(13):
            for pc in range(13):
                vals = []
                for sr in range(2):
                    for sc in range(2):
                        addr = f * 676 + (pr * 2 + sr) * 26 + (pc * 2 + sc)
                        vals.append(feat_mem[addr])
                result.append(max(vals))
    return result


@cocotb.test()
async def test_pool_count(dut):
    """Verify pool writes count and completion."""
    clock = Clock(dut.clk, 100, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    feat_mem = [to_q16(0.5)] * 2704
    cocotb.start_soon(featmap_bram_model(dut, feat_mem))

    dut.enable.value = 1
    await RisingEdge(dut.clk)
    dut.enable.value = 0

    pool_we_count  = 0
    complete_count = 0

    for cycle in range(30_000):
        await RisingEdge(dut.clk)
        if int(dut.pool_we.value) == 1:
            pool_we_count += 1
        if int(dut.complete.value) == 1:
            complete_count += 1
            dut._log.info(f"complete at cycle {cycle}, pool_we count = {pool_we_count}")
            break

    assert complete_count == 1, f"Expected 1 complete pulse, got {complete_count}"
    assert pool_we_count == 676, f"Expected 676 pool writes (4×13×13), got {pool_we_count}"

    dut._log.info("PASS: test_pool_count")


@cocotb.test()
async def test_max_selection(dut):
    """
    Verify that pool outputs match the Python reference for a ramp input.
    Tolerance: exact match (integer comparison, both Q16.16).
    """
    clock = Clock(dut.clk, 100, units="ns")
    cocotb.start_soon(clock.start())

    await reset_dut(dut)

    feat_mem = build_ramp_featmap()
    expected = expected_maxpool(feat_mem)

    cocotb.start_soon(featmap_bram_model(dut, feat_mem))

    dut.enable.value = 1
    await RisingEdge(dut.clk)
    dut.enable.value = 0

    # Collect written values
    written = {}
    for _ in range(30_000):
        await RisingEdge(dut.clk)
        if int(dut.pool_we.value) == 1:
            addr = int(dut.pool_addr.value)
            data = int(dut.pool_data.value)
            # Convert to signed
            if data >= 2**31:
                data -= 2**32
            written[addr] = data

        if int(dut.complete.value) == 1:
            break

    assert len(written) == 676, f"Expected 676 outputs, got {len(written)}"

    errors = 0
    for i in range(676):
        exp = expected[i]
        if exp >= 2**31:
            exp -= 2**32
        got = written.get(i, None)
        if got != exp:
            dut._log.error(f"Output[{i}]: expected {exp}, got {got}")
            errors += 1
        if errors > 5:
            break

    assert errors == 0, f"Max pool output mismatch in {errors} positions"
    dut._log.info("PASS: test_max_selection")
