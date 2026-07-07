# INT8-Quantized MLP Accelerator on FPGA for MNIST Digit Recognition


Implementation of a hardware accelerator for a **Multi-Layer Perceptron (MLP)** quantized to **INT8**, running on an **DE10 FPGA board (Cyclone V)** paired with a **Nios II** soft-processor, for real-time handwritten digit recognition on MNIST.

Full pipeline: **training (Colab) → quantization → Verilog IP core → Qsys/Nios II integration → C firmware → on-board demo**.

---

## Table of Contents

- [Overview](#overview)
- [System Architecture](#system-architecture)
- [Repository Structure](#repository-structure)
- [Requirements](#requirements)
- [Usage](#usage)
  - [1. Training & Quantization (Google Colab)](#1-training--quantization-google-colab)
  - [2. Hardware Synthesis (Quartus)](#2-hardware-synthesis-quartus)
  - [3. Firmware Flashing (Nios II)](#3-firmware-flashing-nios-ii)
  - [4. Running the Demo on Board](#4-running-the-demo-on-board)
- [Quantization Details](#quantization-details)
- [Verilog Modules](#verilog-modules)
- [Avalon-MM Address Map](#avalon-mm-address-map)
- [Results](#results)
- [Notes on Reproducing Results (Parameter Sync)](#notes-on-reproducing-results-parameter-sync)
- [Team Members](#team-members)
- [Full Report](#full-report)

---

## Overview

**Goal:** deploy a compact TinyML model (MLP) for MNIST handwritten digit recognition running entirely on FPGA, using **integer-only arithmetic (INT8/INT32)** with no floating-point unit (FPU).

**Network architecture:**

| Layer | Configuration | Activation |
|---|---|---|
| Layer 1 | Dense(784 → 64) | ReLU |
| Layer 2 | Dense(64 → 10) | Argmax (replaces softmax) |

**Workflow (7 steps):**

1. Train a float32 MLP on Colab (~97% test accuracy).
2. Quantize weights/biases to INT8/INT32 (`SHIFT = 12`).
3. Export `.mif` files (W1, b1, W2, b2) to initialize Quartus ROMs.
4. Generate `test_images.h` — 10 sample MNIST images as C arrays.
5. Synthesize Verilog + `.mif` files with Quartus → `.sof` bitstream.
6. Compile `source.c` and flash firmware to Nios II via JTAG.
7. Run on board: Nios II streams 784 pixels → accelerator IP → Layer1 → Layer2 → argmax → result shown on LEDs/HEX display/UART.

---

## System Architecture

```
Nios II (Avalon-MM Master)
        │  write pixel[i] × 784
        ▼
 input_ram.v  (784 × UINT8, dual-port RAM)
        │  pixel (UINT8)
        ▼
┌─────────────── Layer 1 — Dense(784→64, ReLU) ───────────────┐
│  layer1_ctrl.v (5-state FSM)                                 │
│  w1_rom.v (50176×INT8) ─┐                                    │
│  bias_rom.v (64×INT32) ─┼─► mac.v ─► activation_relu.v      │
└──────────────────────────────────────────────┬───────────────┘
                                                ▼
                          hidden_buffer.v (64 × INT8)
                                                │  a1 (INT8)
                                                ▼
┌─────────────── Layer 2 — Dense(64→10) + argmax ─────────────┐
│  layer2_ctrl.v (FSM, generates oCapture pulse)                │
│  w2_rom.v (640×INT8) ─┐                                      │
│  bias2_rom.v (10×INT32)┼─► mac.v ─► z2_regs[0..9] (INT32)   │
└──────────────────────────────────────────────┬───────────────┘
                                                ▼
                                    argmax.v ─► pred_class[3:0]
                                                │
                                                ▼
                         decoder_hex.v → HEX 7-segment / LED / UART
```

The whole system runs on a **single 50 MHz clock domain**, communicating over the **Avalon-MM bus**. The `tinyml_avalon_0` IP additionally exposes a `conduit_end` (`oPred_export`, `oDone_export`) wired directly to the top level.

Core MLP compute latency: **50,964 cycles ≈ 1.02 ms** @ 50 MHz (Layer 1: 64×786 cycles, Layer 2: 10×66 cycles).

---

## Repository Structure

> Adjust this to match your actual repo layout.

```
.
├── colab/                     # Training & quantization notebook
│   └── TinyML_MNIST.ipynb     # Cells 0–7
├── hdl/                       # Verilog HDL — MLP Accelerator IP Core
│   ├── tinyml_avalon.v        # Top-level Avalon-MM slave
│   ├── input_ram.v
│   ├── layer1_top.v / layer1_ctrl.v
│   ├── layer2_top.v / layer2_ctrl.v
│   ├── w1_rom.v / bias_rom.v
│   ├── w2_rom.v / bias2_rom.v
│   ├── mac.v
│   ├── activation_relu.v
│   ├── argmax.v
│   ├── hidden_buffer.v
│   ├── red_leds.v / switches.v / decoder_hex.v
│   └── New_TinyML.v           # FPGA top-level (Nios II + board I/O)
├── quartus/                   # Quartus project (.qpf, .qsf, Qsys/Platform Designer)
│   └── mif/                   # W1.mif, b1.mif, W2.mif, b2.mif
├── nios2/                     # Nios II firmware (Eclipse/SBT)
│   ├── source.c
│   └── test_images.h
├── docs/
│   └── GROUP19_PROJECT_THHTN.pdf   # Full report
└── README.md
```

---

## Requirements

- **Hardware:** DE10 board (Intel Cyclone V FPGA), USB-Blaster cable.
- **Software:**
  - Intel Quartus Prime (with Platform Designer / Qsys)
  - Nios II Software Build Tools for Eclipse (Nios II SBT)
  - Python 3 + TensorFlow/Keras, NumPy (Google Colab or local)
  - Google Drive (to persist model parameters across Colab sessions)

---

## Usage

### 1. Training & Quantization (Google Colab)

Open the notebook in `colab/` and run the cells in order:

| Cell | Purpose |
|---|---|
| Cell 0 | Mount Google Drive, initialize directories |
| Cell 1 | Load & preprocess MNIST |
| Cell 2 | Train the MLP (Dense 784→64 ReLU → Dense 64→10 Softmax), EarlyStopping |
| Cell 3 | Quantize to INT8/INT32 (W1_q, b1_q, W2_q, b2_q, SHIFT) |
| Cell 4 | *(optional)* Reload saved parameters from Drive, skip retraining |
| Cell 5 | Export `W1.mif`, `b1.mif`, `W2.mif`, `b2.mif` |
| Cell 6 | Generate `test_images.h` (10 test images + true labels + `MLP_SHIFT`) |
| Cell 7 | Visually verify reference predictions (2×5 grid) |

> If retraining isn't needed, just run **Cell 0 → Cell 4 → Cell 5 → Cell 6 → Cell 7**.

Copy the 4 generated `.mif` files into the Quartus project directory (`quartus/mif/`), and copy `test_images.h` into the Nios II project (`nios2/`).

### 2. Hardware Synthesis (Quartus)

1. Open the project in `quartus/` with Quartus Prime.
2. Verify the 4 `.mif` files are placed where `w1_rom.v`, `bias_rom.v`, `w2_rom.v`, `bias2_rom.v` expect them.
3. Open the Qsys/Platform Designer system to check component connections (Nios II, on-chip memory, JTAG UART, `tinyml_avalon_0`, LED/Switch/HEX — see [Address Map](#avalon-mm-address-map)).
4. Compile the full project → generate the `.sof` bitstream.
5. Program the `.sof` onto the board via Quartus Programmer (USB-Blaster).

### 3. Firmware Flashing (Nios II)

1. Open Nios II SBT for Eclipse, create/open a BSP + Application project from `nios2/`.
2. Make sure `test_images.h` matches the `.mif` set just programmed (**must come from the same training/quantization run**).
3. Build the project, then **Run As → Nios II Hardware** to flash the firmware via JTAG.

### 4. Running the Demo on Board

- The Nios II SBT terminal prints predictions for the 10 test images (true label vs. predicted).
- **Red LEDs:** lit = wrong prediction, off = correct.
- **HEX0:** predicted digit — **HEX2:** true label.
- Flip **SW0–SW9** to select and run real-time inference on the corresponding image.

---

## Quantization Details

Symmetric post-training quantization, no fine-tuning required:

```
scale_w = max(|W_float|) / 127
W_q     = round(W_float / scale_w)          # INT8

scale_x = 1 / 255                            # MNIST pixels kept as UINT8 [0,255]
b_q     = round(b_float / (scale_x * scale_w))   # INT32
```

Requantization after Layer 1 uses a **right bit-shift** instead of a floating-point multiply:

```
z1_int = Σ(pixel × W1_q) + b1_q          # INT32
a1     = clamp(z1_int >> SHIFT, 0, 127)  # ReLU + requantize → INT8
```

- `SHIFT = 12` (chosen so the Layer 1 output range fits the INT8 representable range).
- Layer 2 feeds `z2` (INT32) directly into `argmax`, **skipping softmax** entirely, since `argmax(z) = argmax(softmax(z))`.
- Measured accuracy gap between float32 and INT8: **< 1%** (~97.0–97.5% for both).

---

## Verilog Modules

| Module | Function |
|---|---|
| `tinyml_avalon.v` | Top-level IP core, Avalon-MM slave, 4-state control FSM (IDLE → L1 → L2 → DONE) |
| `input_ram.v` | Dual-port RAM, 784×UINT8 (concurrent read/write) |
| `layer1_top.v` / `layer1_ctrl.v` | Dense(784→64, ReLU), 5-state FSM |
| `w1_rom.v` / `bias_rom.v` | M10K ROM holding W1 (50176×INT8), b1 (64×INT32) |
| `mac.v` | Multiply-Accumulate unit, shared between both layers (time-multiplexed) |
| `activation_relu.v` | Requantize (`>> SHIFT`) + ReLU + clamp |
| `hidden_buffer.v` | 64×INT8 buffer between Layer 1 and Layer 2 |
| `layer2_top.v` / `layer2_ctrl.v` | Dense(64→10), generates `oCapture` pulse |
| `w2_rom.v` / `bias2_rom.v` | M10K ROM holding W2 (640×INT8), b2 (10×INT32) |
| `argmax.v` | Compares 10 z2 values → `pred_class[3:0]` |
| `red_leds.v` / `switches.v` / `decoder_hex.v` | Peripherals: LEDs, switches, 7-segment decoder |
| `New_TinyML.v` | FPGA top-level, wires the Nios II system to board pins |

---

## Avalon-MM Address Map

| Component | Address | Notes |
|---|---|---|
| On-chip memory (128 KB) | `0x0002_0000 – 0x0003_FFFF` | Nios II code + data |
| HEX display | `0x0004_1000 – 0x0004_101F` | 6 seven-segment displays |
| JTAG UART | `0x0004_1038 – 0x0004_103F` | `printf()` via Eclipse |
| `tinyml_avalon_0` | `0x0004_1020 – 0x0004_102F` | MLP inference IP |
| `red_leds_0` | `0x0004_1040 – 43` | LEDR[9:0] |
| `switches_0` | `0x0004_1044 – 47` | SW[9:0] |

**`tinyml_avalon_0` registers:**

| Addr | R/W | Name | Function |
|---|---|---|---|
| 0 | W | `PIXEL_DATA` | Write pixel[7:0], auto-incrementing pointer |
| 0 | R | `RESULT` | Read `pred_class[3:0]` |
| 1 | W | `CTRL` | bit0 = start, bit1 = reset write pointer |
| 1 | R | `STATUS` | bit0 = done, bit1 = busy |
| 2 | R/W | `WR_PTR` | Write pointer (debug) |

---

## Results

- **Accuracy:** Float32 ~97.0–97.5% · Quantized INT8 ~97.1–97.5% (gap ~0.02%).
- **10-image test demo:** the system correctly predicts **10/10** images when the `.mif` files and `test_images.h` are generated from the same training/quantization run.
- **Hardware resources:** the W1 ROM (50,176 bytes) is the largest block (~7 M10K blocks); using INT8 instead of float32 cuts memory usage by ~4×.
- On-board predictions **match 100%** with the `mlp_quantized_inference()` Python reference function when using the same parameter set.

Detailed demo screenshots/logs (UART console, LEDs, HEX display) are available in the full report at `docs/GROUP19_PROJECT_THHTN.pdf`.

---

## Notes on Reproducing Results (Parameter Sync)

 Mismatches between board and Python results are almost always caused by files being generated from **different parameter versions** — **not** a bug in the MAC algorithm or the Avalon-MM interface. When rebuilding, make sure the following files come from **the same training/quantization run**:

- `W1.mif`, `b1.mif`, `W2.mif`, `b2.mif`
- `test_images.h`
- `localparam SHIFT` in `activation_relu.v` — **must be manually kept in sync** with `MLP_SHIFT` in `test_images.h` (default `12`, but it changes every time the model is retrained).

---


*Embedded Systems Lab course project — Faculty of Electronics & Telecommunications, University of Science, VNU-HCM.*

---

## Full Report

The full report (architecture, diagrams, logs, demo screenshots, Python↔Verilog logic verification) is available at [`docs/GROUP19_PROJECT_THHTN.pdf`](docs/GROUP19_PROJECT_THHTN.pdf).
