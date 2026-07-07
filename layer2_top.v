// =============================================================================
// layer2_top.v — Layer 2: Dense(64 → 10) + argmax
//
// Thay đổi so với đồ án cũ:
//   - hidden input: 128 → 64 neurons (6-bit addr thay 7-bit)
//   - w2_rom: 1280 → 640 words, ADDR_WIDTH 11 → 10
//   - Thêm bias2_rom (b2.mif) — đồ án cũ Layer 2 không có bias
//   - z2_regs lưu (mac_result + bias2) thay vì chỉ mac_result
//   - argmax vẫn dùng 10 registers INT32
//
// Pipeline: hidden_buffer (1-cycle) → MAC (tích lũy) → + bias2 → z2_regs → argmax
// Không có activation sau Layer 2 (softmax chỉ cần argmax trên hardware)
// =============================================================================

module layer2_top (
    input        iClk,
    input        iReset_n,
    input        iStart,

    // Từ hidden_buffer (INT8)
    input  signed [7:0] iHidden_data,

    // hidden_buffer read address/CS
    output [5:0]  oAddr_hidden,        // 6-bit: 0..63
    output        oCS_n_hidden,

    output        oDone_l2,
    output [3:0]  oPred_class
);

wire [9:0]  addr_w2;
wire [3:0]  addr_bias2;
wire        cs_n_w2, cs_n_bias2, cs_n_mac, clear_mac;
wire        capture;
wire [3:0]  current_j;
wire signed [7:0]  w2_data;
wire signed [31:0] bias2_data;
wire signed [31:0] mac_result;

// Sign-extend INT8 activation → INT16 (signed × signed MAC)
wire signed [15:0] hidden_extended;
assign hidden_extended = {{8{iHidden_data[7]}}, iHidden_data};

// 10 thanh ghi z2 (INT32) lưu kết quả mỗi output neuron
reg signed [31:0] z2_regs [9:0];

integer k;
initial begin
    for (k = 0; k < 10; k = k + 1)
        z2_regs[k] = 32'sd0;
end

always @(posedge iClk or negedge iReset_n) begin
    if (!iReset_n) begin
        for (k = 0; k < 10; k = k + 1)
            z2_regs[k] <= 32'sd0;
    end else if (capture) begin
        // Lưu MAC result + bias2 vào z2_regs[current_j]
        z2_regs[current_j] <= mac_result + bias2_data;
    end
end

// ── Controller ─────────────────────────────────────────────────────────────
layer2_ctrl u_ctrl (
    .iClk         (iClk),
    .iReset_n     (iReset_n),
    .iStart       (iStart),
    .oAddr_hidden (oAddr_hidden),
    .oCS_n_hidden (oCS_n_hidden),
    .oAddr_w2     (addr_w2),
    .oCS_n_w2     (cs_n_w2),
    .oAddr_bias2  (addr_bias2),
    .oCS_n_bias2  (cs_n_bias2),
    .oCS_n_mac    (cs_n_mac),
    .oClear_mac   (clear_mac),
    .oCapture     (capture),
    .oCurrent_j   (current_j),
    .oDone_l2     (oDone_l2)
);

// ── Weight ROM W2 (64×10 = 640 words × INT8) ──────────────────────────────
w2_rom u_w2_rom (
    .iClk          (iClk),
    .iChipSelect_n (cs_n_w2),
    .iAddr         (addr_w2),
    .oData         (w2_data)
);

// ── Bias ROM b2 (10 words × INT32) ────────────────────────────────────────
bias2_rom u_bias2_rom (
    .iClk          (iClk),
    .iChipSelect_n (cs_n_bias2),
    .iAddr         (addr_bias2),
    .oData         (bias2_data)
);

// ── MAC ────────────────────────────────────────────────────────────────────
mac u_mac (
    .iClk          (iClk),
    .iReset_n      (iReset_n),
    .iChipSelect_n (cs_n_mac),
    .iClear        (clear_mac),
    .iA            (hidden_extended),   // INT16 (sign-extended INT8 activation)
    .iB            (w2_data),           // INT8  (weight)
    .oResult       (mac_result)         // INT32 (accumulator)
);

// ── Argmax (thay softmax — chỉ cần max index trên hardware) ───────────────
argmax u_argmax (
    .iZ2_0  (z2_regs[0]),  .iZ2_1  (z2_regs[1]),
    .iZ2_2  (z2_regs[2]),  .iZ2_3  (z2_regs[3]),
    .iZ2_4  (z2_regs[4]),  .iZ2_5  (z2_regs[5]),
    .iZ2_6  (z2_regs[6]),  .iZ2_7  (z2_regs[7]),
    .iZ2_8  (z2_regs[8]),  .iZ2_9  (z2_regs[9]),
    .oClass (oPred_class)
);

endmodule