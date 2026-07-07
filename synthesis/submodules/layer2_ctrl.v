// =============================================================================
// layer2_ctrl.v — FSM điều khiển Layer 2: Dense(64 → 10, softmax→argmax)
//
// Thay đổi so với đồ án cũ:
//   - cnt_i: 8-bit (0..127) → 7-bit (0..63)  vì hidden layer = 64
//   - oAddr_hidden: 7-bit → 6-bit
//   - oAddr_w2: 11-bit → 10-bit  (640 = 64*10 < 2^10)
//   - Địa chỉ W2 = i*10 + j
//   - Thêm oAddr_bias2, oCS_n_bias2 để đọc bias Layer 2 (b2.mif)
//   - oCapture: giữ nguyên (pulse lưu MAC result vào z2_regs)
// =============================================================================

module layer2_ctrl (
    input        iClk,
    input        iReset_n,
    input        iStart,

    // --- hidden_buffer read port ---
    output reg [5:0]  oAddr_hidden,    // 6-bit: 0..63
    output reg        oCS_n_hidden,

    // --- w2_rom port (640 words, 10-bit addr) ---
    output reg [9:0]  oAddr_w2,
    output reg        oCS_n_w2,

    // --- bias2_rom port (10 words, 4-bit addr) --- [MỚI]
    output reg [3:0]  oAddr_bias2,
    output reg        oCS_n_bias2,

    // --- MAC controls ---
    output            oCS_n_mac,       // wire: pipeline delayed
    output reg        oClear_mac,

    // --- Output registers control ---
    output reg        oCapture,        // Pulse lưu MAC + bias vào z2_regs
    output reg [3:0]  oCurrent_j,      // Neuron index hiện tại (0..9)
    output reg        oDone_l2
);

    localparam IDLE     = 3'd0;
    localparam CLEAR    = 3'd1;
    localparam RUN      = 3'd2;
    localparam STORE    = 3'd3;
    localparam FINISHED = 3'd4;

    reg [2:0] state;
    reg [6:0] cnt_i;   // Loop qua 64 hidden inputs (0..63)
    reg [3:0] cnt_j;   // Loop qua 10 output neurons (0..9)

    // Pipeline delay 2 cycle
    reg [1:0] mac_en_pipe;

    always @(posedge iClk or negedge iReset_n) begin
        if (!iReset_n)
            mac_en_pipe <= 2'b00;
        else
            mac_en_pipe <= {mac_en_pipe[0], (state == RUN)};
    end

    assign oCS_n_mac = ~(mac_en_pipe[1]);

    always @(posedge iClk or negedge iReset_n) begin
        if (!iReset_n) begin
            state         <= IDLE;
            cnt_i         <= 7'd0;
            cnt_j         <= 4'd0;
            oDone_l2      <= 1'b0;
            oCS_n_hidden  <= 1'b1;
            oCS_n_w2      <= 1'b1;
            oCS_n_bias2   <= 1'b1;
            oClear_mac    <= 1'b0;
            oCapture      <= 1'b0;
            oCurrent_j    <= 4'd0;
            oAddr_hidden  <= 6'd0;
            oAddr_w2      <= 10'd0;
            oAddr_bias2   <= 4'd0;
        end else begin
            case (state)
                IDLE: begin
                    oDone_l2 <= 1'b0;
                    if (iStart) begin
                        cnt_j <= 4'd0;
                        state <= CLEAR;
                    end
                end

                CLEAR: begin
                    oAddr_hidden <= 6'd0;
                    oAddr_w2     <= {6'd0, cnt_j};   // 0*10 + j
                    oAddr_bias2  <= cnt_j;            // bias[j]

                    oCS_n_hidden <= 1'b0;
                    oCS_n_w2     <= 1'b0;
                    oCS_n_bias2  <= 1'b0;
                    oClear_mac   <= 1'b1;

                    cnt_i <= 7'd0;
                    state <= RUN;
                end

                RUN: begin
                    oClear_mac   <= 1'b0;
                    oCS_n_hidden <= 1'b0;
                    oCS_n_w2     <= 1'b0;

                    // Prefetch địa chỉ tiếp theo
                    if (cnt_i <= 7'd62) begin
                        oAddr_hidden <= cnt_i[5:0] + 6'd1;
                        // addr_w2 = (cnt_i+1)*10 + cnt_j
                        oAddr_w2 <= (({3'b0, cnt_i} + 10'd1) * 10'd10) + {6'b0, cnt_j};
                    end

                    // 64 inputs + 2 pipeline drain = 66 cycles
                    if (cnt_i < (7'd64 + 7'd1)) begin
                        cnt_i <= cnt_i + 7'd1;
                    end else begin
                        oCS_n_hidden <= 1'b1;
                        oCS_n_w2     <= 1'b1;
                        cnt_i        <= 7'd0;
                        state        <= STORE;
                    end
                end

                STORE: begin
                    oCapture   <= 1'b1;     // layer2_top lưu (mac_result + bias2) vào z2_regs[j]
                    oCurrent_j <= cnt_j;
                    state      <= FINISHED;
                end

                FINISHED: begin
                    oCapture    <= 1'b0;
                    oCS_n_bias2 <= 1'b1;

                    if (cnt_j < 4'd9) begin
                        cnt_j <= cnt_j + 4'd1;
                        state <= CLEAR;
                    end else begin
                        oDone_l2 <= 1'b1;
                        state    <= IDLE;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule