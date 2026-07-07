// =============================================================================
// layer1_top.v — Layer 1: Dense(784 → 64, activation='relu')
//
// Thay đổi so với đồ án cũ:
//   - 128 neurons → 64 neurons (Dense(64) theo model Kaggle)
//   - activation_leaky_relu → activation_relu (model Kaggle dùng 'relu')
//   - oAddr_buf, oWE_buf: 7-bit → 6-bit
//   - oAct_out: vẫn INT8
//   - w1_rom: ADDR_WIDTH 17 → 16, DEPTH 100352 → 50176
//   - bias_rom: ADDR_WIDTH 7 → 6, DEPTH 128 → 64
//
// Pixel UINT8 được zero-extend lên signed 16-bit trước khi nhân với weight INT8.
// MAC tích lũy INT32, activation output INT8.
// =============================================================================

module layer1_top (
    input        iClk,
    input        iReset_n,
    input        iStart,
    output       oDone_l1,

    // Input RAM interface — kết nối tới input_ram bên ngoài (qua tinyml_avalon)
    output [9:0]        oAddr_input,
    output              oCS_n_input,
    input  [7:0]        iInput_data,     // UNSIGNED 8-bit pixel

    // Hidden buffer write port
    output [5:0]         oAddr_buf,      // 6-bit: 0..63
    output               oWE_buf,
    output signed [7:0]  oAct_out        // INT8 activation output
);

wire [15:0] addr_w1;
wire [5:0]  addr_bias;
wire        cs_n_w1, cs_n_bias;
wire        cs_n_mac, clear_mac;
wire        cs_n_act;

wire signed [7:0]  rom_w1_data;
wire signed [31:0] rom_bias_data;
wire signed [31:0] mac_result;

// Zero-extend unsigned pixel to signed 16-bit
// Pixel 0–255 → INT16 0–255 (dương, không bị hiểu sai dấu)
wire signed [15:0] input_extended;
assign input_extended = {8'b0, iInput_data};

// ── Controller ─────────────────────────────────────────────────────────────
layer1_ctrl u_ctrl (
    .iClk        (iClk),
    .iReset_n    (iReset_n),
    .iStart      (iStart),
    .oDone_l1    (oDone_l1),

    .oAddr_input (oAddr_input),
    .oCS_n_input (oCS_n_input),
    .oAddr_w1    (addr_w1),
    .oCS_n_w1    (cs_n_w1),
    .oAddr_bias  (addr_bias),
    .oCS_n_bias  (cs_n_bias),

    .oCS_n_mac   (cs_n_mac),
    .oClear_mac  (clear_mac),
    .oCS_n_act   (cs_n_act),

    .oAddr_buf   (oAddr_buf),
    .oWE_buf     (oWE_buf)
);

// ── Weight ROM W1 (784×64 = 50176 words × INT8) ───────────────────────────
w1_rom u_w1_rom (
    .iClk          (iClk),
    .iChipSelect_n (cs_n_w1),
    .iAddr         (addr_w1),
    .oData         (rom_w1_data)
);

// ── Bias ROM b1 (64 words × INT32) ────────────────────────────────────────
bias_rom u_bias_rom (
    .iClk          (iClk),
    .iChipSelect_n (cs_n_bias),
    .iAddr         (addr_bias),
    .oData         (rom_bias_data)
);

// ── MAC ────────────────────────────────────────────────────────────────────
mac u_mac (
    .iClk          (iClk),
    .iReset_n      (iReset_n),
    .iChipSelect_n (cs_n_mac),
    .iClear        (clear_mac),
    .iA            (input_extended),   // INT16 (zero-extended pixel)
    .iB            (rom_w1_data),      // INT8  (weight)
    .oResult       (mac_result)        // INT32 (accumulator)
);

// ── Activation: ReLU (thay Leaky ReLU của đồ án cũ) ───────────────────────
activation_relu u_act (
    .iChipSelect_n (cs_n_act),
    .iMac          (mac_result),
    .iBias         (rom_bias_data),
    .oData         (oAct_out)          // INT8
);

endmodule