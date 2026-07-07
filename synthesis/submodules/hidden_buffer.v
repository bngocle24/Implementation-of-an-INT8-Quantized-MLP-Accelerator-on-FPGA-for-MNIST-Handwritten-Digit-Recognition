// =============================================================================
// hidden_buffer.v — 64 × INT8 inter-layer buffer
//
// Lưu output của Layer 1 (64 neurons × INT8) để Layer 2 đọc.
// Thay đổi so với đồ án cũ: 128 neurons → 64 neurons (Dense(64) thay Dense(128))
//
// Layer 1 ghi tuần tự (j=0..63) qua write port.
// Layer 2 đọc tuần tự qua registered read port (1-cycle latency).
// Write và Read không overlap (L1 xong hoàn toàn trước khi L2 bắt đầu).
// =============================================================================

module hidden_buffer (
    input        iClk,

    // --- Write port (Layer 1 → buffer) ---
    input        iWE,
    input [5:0]  iAddr_wr,               // 6-bit: 0..63
    input signed [7:0] iData_in,         // INT8 từ activation_relu

    // --- Read port (buffer → Layer 2, 1-cycle latency) ---
    input        iCS_n_rd,
    input [5:0]  iAddr_rd,               // 6-bit: 0..63
    output reg signed [7:0] oData_out    // INT8 output
);

    reg signed [7:0] mem [63:0];         // 64 × INT8

    integer k;
    initial begin
        for (k = 0; k < 64; k = k + 1)
            mem[k] = 8'sd0;
    end

    // Write port
    always @(posedge iClk) begin
        if (iWE)
            mem[iAddr_wr] <= iData_in;
    end

    // Read port (registered, 1-cycle latency — khớp với ROM interface)
    reg signed [7:0] q_reg;
    always @(posedge iClk) begin
        q_reg <= mem[iAddr_rd];
    end
    always @(posedge iClk) begin
        if (!iCS_n_rd)
            oData_out <= q_reg;
    end

endmodule