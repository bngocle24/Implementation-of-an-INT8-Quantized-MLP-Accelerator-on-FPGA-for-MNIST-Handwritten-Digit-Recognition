# Implementation-of-an-INT8-Quantized-MLP-Accelerator-on-FPGA-for-MNIST-Handwritten-Digit-Recognition
FPGA-based MLP accelerator (INT8 quantized) for MNIST digit recognition, built with Verilog HDL + Nios II soft-core on Cyclone V.
# MLP Accelerator INT8 trên FPGA cho bài toán MNIST

> Đồ án môn **Thực hành Hệ thống Nhúng** — Khoa Điện tử Viễn thông, Trường Đại học Khoa học Tự nhiên, ĐHQG-HCM (nhóm 19)

Hiện thực một bộ tăng tốc phần cứng (hardware accelerator) cho mạng nơ-ron nhiều lớp (MLP) đã được **lượng tử hóa INT8**, chạy trên FPGA **DE10 (Cyclone V)** kết hợp soft-processor **Nios II**, phục vụ bài toán nhận dạng chữ số viết tay MNIST theo thời gian thực.

Toàn bộ pipeline: **huấn luyện (Colab) → lượng tử hóa → IP Core Verilog → tích hợp Qsys/Nios II → firmware C → demo trên board**.

---

## Mục lục

- [Tổng quan](#tổng-quan)
- [Kiến trúc hệ thống](#kiến-trúc-hệ-thống)
- [Cấu trúc thư mục](#cấu-trúc-thư-mục)
- [Yêu cầu môi trường](#yêu-cầu-môi-trường)
- [Hướng dẫn sử dụng](#hướng-dẫn-sử-dụng)
  - [1. Huấn luyện & lượng tử hóa (Google Colab)](#1-huấn-luyện--lượng-tử-hóa-google-colab)
  - [2. Tổng hợp phần cứng (Quartus)](#2-tổng-hợp-phần-cứng-quartus)
  - [3. Nạp firmware (Nios II)](#3-nạp-firmware-nios-ii)
  - [4. Chạy demo trên board](#4-chạy-demo-trên-board)
- [Chi tiết lượng tử hóa](#chi-tiết-lượng-tử-hóa)
- [Module Verilog](#module-verilog)
- [Bản đồ địa chỉ Avalon-MM](#bản-đồ-địa-chỉ-avalon-mm)
- [Kết quả](#kết-quả)
- [Lưu ý khi tái tạo (đồng bộ tham số)](#lưu-ý-khi-tái-tạo-đồng-bộ-tham-số)
- [Thành viên nhóm](#thành-viên-nhóm)
- [Tài liệu tham khảo / Báo cáo đầy đủ](#tài-liệu-tham-khảo--báo-cáo-đầy-đủ)

---

## Tổng quan

**Mục tiêu:** triển khai một mô hình TinyML (MLP) nhận dạng chữ số viết tay MNIST chạy trực tiếp trên FPGA, không dùng đơn vị dấu phẩy động (FPU) mà tính toán hoàn toàn trên số nguyên (INT8/INT32).

**Kiến trúc mạng:**

| Lớp | Cấu hình | Kích hoạt |
|---|---|---|
| Layer 1 | Dense(784 → 64) | ReLU |
| Layer 2 | Dense(64 → 10) | Argmax (thay softmax) |

**Luồng hoạt động (7 bước):**

1. Huấn luyện MLP float32 trên Colab (~97% accuracy).
2. Lượng tử hóa trọng số/bias sang INT8/INT32 (`SHIFT = 12`).
3. Xuất file `.mif` (W1, b1, W2, b2) nạp vào ROM Quartus.
4. Sinh `test_images.h` — 10 ảnh MNIST mẫu dạng mảng C.
5. Tổng hợp Verilog + `.mif` bằng Quartus → file `.sof`.
6. Biên dịch `source.c` + nạp firmware vào Nios II qua JTAG.
7. Chạy trên board: Nios II gửi 784 pixel → IP accelerator → Layer1 → Layer2 → argmax → hiển thị kết quả qua LED/HEX/UART.

---

## Kiến trúc hệ thống

```
Nios II (Avalon-MM Master)
        │  ghi pixel[i] × 784
        ▼
 input_ram.v  (784 × UINT8, dual-port RAM)
        │  pixel (UINT8)
        ▼
┌─────────────── Layer 1 — Dense(784→64, ReLU) ───────────────┐
│  layer1_ctrl.v (FSM 5 trạng thái)                            │
│  w1_rom.v (50176×INT8) ─┐                                    │
│  bias_rom.v (64×INT32) ─┼─► mac.v ─► activation_relu.v      │
└──────────────────────────────────────────────┬───────────────┘
                                                ▼
                          hidden_buffer.v (64 × INT8)
                                                │  a1 (INT8)
                                                ▼
┌─────────────── Layer 2 — Dense(64→10) + argmax ─────────────┐
│  layer2_ctrl.v (FSM, phát xung oCapture)                     │
│  w2_rom.v (640×INT8) ─┐                                      │
│  bias2_rom.v (10×INT32)┼─► mac.v ─► z2_regs[0..9] (INT32)   │
└──────────────────────────────────────────────┬───────────────┘
                                                ▼
                                    argmax.v ─► pred_class[3:0]
                                                │
                                                ▼
                         decoder_hex.v → HEX 7-segment / LED / UART
```

Toàn bộ hệ thống chạy trên **một miền xung nhịp duy nhất 50 MHz**, giao tiếp qua bus **Avalon-MM**, riêng IP `tinyml_avalon_0` xuất thêm `conduit_end` (`oPred_export`, `oDone_export`) trực tiếp ra top-level.

Thời gian tính toán lõi MLP: **50,964 chu kỳ ≈ 1.02 ms** @ 50 MHz (Layer 1: 64×786 cycles, Layer 2: 10×66 cycles).

---

## Cấu trúc thư mục

> Điều chỉnh lại cho khớp với cấu trúc thật của repo.

```
.
├── colab/                     # Notebook huấn luyện & lượng tử hóa
│   └── TinyML_MNIST.ipynb     # Cell 0–7
├── hdl/                       # Verilog HDL — IP Core MLP Accelerator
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
│   └── New_TinyML.v           # Top-level FPGA (Nios II + I/O board)
├── quartus/                   # Project Quartus (.qpf, .qsf, Qsys/Platform Designer)
│   └── mif/                   # W1.mif, b1.mif, W2.mif, b2.mif
├── nios2/                     # Firmware Nios II (Eclipse/SBT)
│   ├── source.c
│   └── test_images.h
├── docs/
│   └── GROUP19_PROJECT_THHTN.pdf   # Báo cáo đầy đủ
└── README.md
```

---

## Yêu cầu môi trường

- **Phần cứng:** Board DE10 (FPGA Intel Cyclone V), cáp USB-Blaster.
- **Phần mềm:**
  - Intel Quartus Prime (kèm Platform Designer / Qsys)
  - Nios II Software Build Tools for Eclipse (Nios II SBT)
  - Python 3 + TensorFlow/Keras, NumPy (chạy trên Google Colab hoặc local)
  - Google Drive (lưu tham số mô hình giữa các phiên Colab)

---

## Hướng dẫn sử dụng

### 1. Huấn luyện & lượng tử hóa (Google Colab)

Mở notebook trong `colab/` và chạy tuần tự các cell:

| Cell | Chức năng |
|---|---|
| Cell 0 | Mount Google Drive, khởi tạo thư mục |
| Cell 1 | Tải & tiền xử lý MNIST |
| Cell 2 | Huấn luyện MLP (Dense 784→64 ReLU → Dense 64→10 Softmax), EarlyStopping |
| Cell 3 | Lượng tử hóa INT8/INT32 (W1_q, b1_q, W2_q, b2_q, SHIFT) |
| Cell 4 | *(tùy chọn)* Tải lại tham số đã lưu từ Drive, bỏ qua train lại |
| Cell 5 | Xuất `W1.mif`, `b1.mif`, `W2.mif`, `b2.mif` |
| Cell 6 | Sinh `test_images.h` (10 ảnh test + nhãn thật + `MLP_SHIFT`) |
| Cell 7 | Xác minh trực quan kết quả tham chiếu (grid 2×5) |

> Nếu không cần huấn luyện lại: chạy **Cell 0 → Cell 4 → Cell 5 → Cell 6 → Cell 7**.

Copy 4 file `.mif` sinh ra vào thư mục project Quartus (`quartus/mif/`), và copy `test_images.h` vào project Nios II (`nios2/`).

### 2. Tổng hợp phần cứng (Quartus)

1. Mở project trong `quartus/` bằng Quartus Prime.
2. Kiểm tra 4 file `.mif` đã được đặt đúng vị trí mà `w1_rom.v`, `bias_rom.v`, `w2_rom.v`, `bias2_rom.v` trỏ tới.
3. Mở hệ thống Qsys/Platform Designer để kiểm tra kết nối các component (Nios II, on-chip memory, JTAG UART, `tinyml_avalon_0`, LED/Switch/HEX — xem [Bản đồ địa chỉ](#bản-đồ-địa-chỉ-avalon-mm)).
4. Compile toàn bộ project → sinh file `.sof`.
5. Nạp `.sof` vào board qua Quartus Programmer (USB-Blaster).

### 3. Nạp firmware (Nios II)

1. Mở Nios II SBT for Eclipse, tạo/mở BSP + Application project từ `nios2/`.
2. Đảm bảo `test_images.h` khớp với bộ `.mif` vừa nạp (**cùng một lần huấn luyện/lượng tử hóa**).
3. Build project, sau đó **Run As → Nios II Hardware** để flash firmware qua JTAG.

### 4. Chạy demo trên board

- Terminal Nios II SBT hiển thị kết quả dự đoán 10 ảnh test (nhãn thật vs. dự đoán).
- **LED đỏ:** sáng = dự đoán sai, tắt = dự đoán đúng.
- **HEX0:** chữ số dự đoán — **HEX2:** nhãn thật.
- Bật **SW0–SW9** để chọn và chạy inference cho ảnh tương ứng theo thời gian thực.

---

## Chi tiết lượng tử hóa

Lượng tử hóa đối xứng post-training, không cần fine-tune:

```
scale_w = max(|W_float|) / 127
W_q     = round(W_float / scale_w)          # INT8

scale_x = 1 / 255                            # pixel MNIST giữ nguyên UINT8 [0,255]
b_q     = round(b_float / (scale_x * scale_w))   # INT32
```

Requantize sau Layer 1 dùng **dịch bit phải** thay vì nhân số thực:

```
z1_int = Σ(pixel × W1_q) + b1_q          # INT32
a1     = clamp(z1_int >> SHIFT, 0, 127)  # ReLU + requantize → INT8
```

- `SHIFT = 12` (chọn sao cho miền giá trị sau Layer 1 phù hợp khoảng biểu diễn INT8).
- Layer 2 xuất trực tiếp `z2` (INT32) vào `argmax`, **không dùng softmax** vì `argmax(z) = argmax(softmax(z))`.
- Chênh lệch accuracy giữa float32 và INT8 trong thực nghiệm: **< 1%** (~97.0–97.5% cả hai).

---

## Module Verilog

| Module | Chức năng |
|---|---|
| `tinyml_avalon.v` | Top-level IP Core, Avalon-MM Slave, FSM điều phối 4 trạng thái (IDLE → L1 → L2 → DONE) |
| `input_ram.v` | Dual-port RAM 784×UINT8 (ghi/đọc đồng thời) |
| `layer1_top.v` / `layer1_ctrl.v` | Dense(784→64, ReLU), FSM 5 trạng thái |
| `w1_rom.v` / `bias_rom.v` | ROM M10K chứa W1 (50176×INT8), b1 (64×INT32) |
| `mac.v` | Multiply-Accumulate dùng chung cho cả 2 lớp (time-multiplexing) |
| `activation_relu.v` | Requantize (`>> SHIFT`) + ReLU + clamp |
| `hidden_buffer.v` | Buffer 64×INT8 giữa Layer 1 và Layer 2 |
| `layer2_top.v` / `layer2_ctrl.v` | Dense(64→10), phát xung `oCapture` |
| `w2_rom.v` / `bias2_rom.v` | ROM M10K chứa W2 (640×INT8), b2 (10×INT32) |
| `argmax.v` | So sánh 10 giá trị z2 → `pred_class[3:0]` |
| `red_leds.v` / `switches.v` / `decoder_hex.v` | Ngoại vi: LED, công tắc, giải mã 7-segment |
| `New_TinyML.v` | Top-level FPGA, kết nối hệ thống Nios II ra chân board |

---

## Bản đồ địa chỉ Avalon-MM

| Component | Địa chỉ | Ghi chú |
|---|---|---|
| On-chip memory (128 KB) | `0x0002_0000 – 0x0003_FFFF` | code + data Nios II |
| HEX display | `0x0004_1000 – 0x0004_101F` | 6 màn 7-seg |
| JTAG UART | `0x0004_1038 – 0x0004_103F` | `printf()` qua Eclipse |
| `tinyml_avalon_0` | `0x0004_1020 – 0x0004_102F` | IP inference MLP |
| `red_leds_0` | `0x0004_1040 – 43` | LEDR[9:0] |
| `switches_0` | `0x0004_1044 – 47` | SW[9:0] |

**Thanh ghi của `tinyml_avalon_0`:**

| Addr | R/W | Tên | Chức năng |
|---|---|---|---|
| 0 | W | `PIXEL_DATA` | Ghi từng pixel[7:0], tự tăng con trỏ |
| 0 | R | `RESULT` | Đọc `pred_class[3:0]` |
| 1 | W | `CTRL` | bit0 = start, bit1 = reset con trỏ |
| 1 | R | `STATUS` | bit0 = done, bit1 = busy |
| 2 | R/W | `WR_PTR` | Con trỏ ghi (debug) |

---

## Kết quả

- **Accuracy:** Float32 ~97.0–97.5% · Quantized INT8 ~97.1–97.5% (chênh lệch ~0.02%).
- **Demo 10 ảnh test:** hệ thống dự đoán đúng **10/10** khi 4 file `.mif` và `test_images.h` cùng sinh từ một lần huấn luyện/lượng tử hóa.
- **Tài nguyên phần cứng:** ROM cho W1 (50,176 byte) là khối lớn nhất (~7 M10K block); dùng INT8 thay vì float32 giúp giảm ~4 lần bộ nhớ.
- Kết quả dự đoán trên board **trùng khớp 100%** với hàm mô phỏng `mlp_quantized_inference()` chạy trên Python khi dùng cùng bộ tham số.

Ảnh/log demo chi tiết (console UART, LED, HEX) xem trong báo cáo đầy đủ tại `docs/GROUP19_PROJECT_THHTN.pdf`.

---

## Lưu ý khi tái tạo (đồng bộ tham số)

⚠️ Sai lệch kết quả giữa board và Python **hầu như luôn** do các file không cùng một phiên bản tham số, **không phải lỗi thuật toán MAC hay Avalon-MM**. Khi build lại, đảm bảo các file sau được sinh **từ cùng một lần huấn luyện/lượng tử hóa**:

- `W1.mif`, `b1.mif`, `W2.mif`, `b2.mif`
- `test_images.h`
- `localparam SHIFT` trong `activation_relu.v` — **phải khớp thủ công** với `MLP_SHIFT` trong `test_images.h` (mặc định `12`, nhưng thay đổi mỗi lần train lại mô hình).

---

## Thành viên nhóm

| MSSV | Họ tên | Công việc |
|---|---|---|
| 22207001 | Lê Trần Khánh An | Huấn luyện mô hình AI trên Google Colab |
| 22207107 | Lê Thanh Vy | Thiết kế IP, xây dựng hệ thống phần cứng |
| 22207116 | Lê Trần Anh Kiệt | Thiết kế IP, xây dựng hệ thống phần cứng |
| 22207119 | Lê Hoàng Bảo Ngọc | Xây dựng phần mềm (firmware Nios II) |

*Đồ án môn Thực hành Hệ thống Nhúng — Khoa Điện tử Viễn thông, Trường Đại học Khoa học Tự nhiên, ĐHQG-HCM.*

---

## Tài liệu tham khảo / Báo cáo đầy đủ

Báo cáo chi tiết (kiến trúc, sơ đồ, log, hình ảnh demo, kiểm chứng logic Python↔Verilog) được lưu tại [`docs/GROUP19_PROJECT_THHTN.pdf`](docs/GROUP19_PROJECT_THHTN.pdf).
