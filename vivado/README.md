# Vivado Project Setup Guide

## Steps to create the Vivado block design for PYNQ-Z1

### 1. Create Project

1. Open Vivado → **File → New Project**
2. Name: `cnn_accelerator`
3. Location: this directory (`vivado/`)
4. Type: **RTL Project**, do NOT specify sources yet
5. Part: `xc7z020clg400-1` (PYNQ-Z1)

### 2. Add RTL Sources

- Add all `.sv` files from `../rtl/`
- Add all `.svh` files from `../rtl/weights/`
- Add `constraints.xdc`
- Set `axi_wrapper.sv` as the top module

### 3. Package as Custom IP

1. **Tools → Create and Package New IP**
2. Choose **Package your current project**
3. IP name: `cnn_accelerator`, version `1.0`, vendor `user`
4. In **Ports and Interfaces**:
   - Vivado auto-detects AXI4-Lite from `s_axi_*` signal names
   - Verify the interface is named `S_AXI` and is AXI4-Lite
5. **Review and Package** → Finish

### 4. Create Block Design

1. **Create Block Design**: name `cnn_system`
2. **Add IP**:
   - `ZYNQ7 Processing System`
   - Click **Run Block Automation** → Apply Board Preset (for PYNQ-Z1)
   - In PS settings → **PS-PL Configuration** → **AXI Non-Secure Enablement** → enable `GP0`
   - In PS settings → **Clock Configuration** → set **PL Fabric Clock 0** to **10 MHz**
   - `AXI Interconnect` (1 master, 1 slave)
   - `cnn_accelerator_v1_0`

3. **Run Connection Automation**:
   - Connect `FCLK_CLK0` (10 MHz) to all IP clocks
   - Connect `FCLK_RESET0_N` to all resets
   - AXI Interconnect: M_AXI_GP0 (PS) → S00_AXI (interconnect) → M00_AXI → S_AXI (CNN)

### 5. Address Assignment

Open **Address Editor**:
- `cnn_accelerator_0 / S_AXI`: Base = `0x43C0_0000`, Size = `64K`

This matches the `BASE_ADDR` in `pynq/cnn_overlay.py`.

### 6. Validate and Generate

1. **Tools → Validate Design** (should show 0 errors)
2. Right-click block design → **Generate Output Products**
3. Right-click block design → **Create HDL Wrapper** (let Vivado manage)
4. **Generate Bitstream** (~15–20 minutes)

### 7. Export Files for PYNQ

After bitstream generation:

```bash
# Copy bitstream
cp cnn_accelerator/cnn_accelerator.runs/impl_1/cnn_system_wrapper.bit ../pynq/cnn_overlay.bit

# Copy hardware handoff file
cp cnn_accelerator/cnn_accelerator.gen/sources_1/bd/cnn_system/hw_handoff/cnn_system.hwh ../pynq/cnn_overlay.hwh
```

Both `.bit` and `.hwh` must be in the same directory with the same base name
for PYNQ overlay loading to work.

### 8. Deploy on PYNQ-Z1

1. Copy `pynq/cnn_overlay.bit`, `pynq/cnn_overlay.hwh`, and `pynq/cnn_overlay.py`
   to the PYNQ board (via scp or SD card).
2. Open Jupyter notebook server on the PYNQ board.
3. Run `demo.ipynb`.

## Resource Utilization (estimated, XC7Z020-1)

| Resource     | Used      | Available | Utilization |
|-------------|-----------|-----------|-------------|
| LUT          | ~8,000    | 53,200    | ~15%        |
| FF           | ~3,000    | 106,400   | ~3%         |
| BRAM (18K)   | ~20        | 140       | ~14%        |
| DSP48        | ~4         | 220       | ~2%         |

FC weights (10×676×32 = 216 Kbits) will use ~6 BRAM18 blocks.
Conv weights (4×9×32 = 1.15 Kbits) will use LUTs.
