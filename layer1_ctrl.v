// =============================================================================
// layer1_ctrl.v — FSM điều khiển Layer 1: Dense(784 → 64, ReLU)
//
// Thay đổi so với đồ án cũ:
//   - cnt_j: 7-bit (0..127) → 6-bit (0..63)  vì Dense(64) thay Dense(128)
//   - oAddr_w1: 17-bit → 16-bit  (50176 = 784*64 < 2^16)
//   - oAddr_bias: 7-bit → 6-bit
//   - oAddr_buf:  7-bit → 6-bit
//   - Địa chỉ W1 = i*64 + j  (thay vì i*128 + j)
//   - Activation: activation_relu thay activation_leaky_relu
//
// Vòng lặp: j=0..63 (neuron), mỗi j tích lũy 784 MAC từ input i=0..783
// Pipeline: 2-cycle latency của altsyncram → mac_en_pipe[1]
// =============================================================================

module layer1_ctrl (
    input        iClk,
    input        iReset_n,
    input        iStart,

    output reg [9:0]  oAddr_input,    // 0..783
    output reg [15:0] oAddr_w1,       // 0..50175 (784*64-1)
    output reg [5:0]  oAddr_bias,     // 0..63

    output reg        oCS_n_input,
    output reg        oCS_n_w1,
    output reg        oCS_n_bias,

    output            oCS_n_mac,      // wire: delayed pipeline enable
    output reg        oClear_mac,
    output reg        oCS_n_act,

    output reg [5:0]  oAddr_buf,      // 0..63
    output reg        oWE_buf,

    output reg        oDone_l1
);

    localparam IDLE     = 3'd0;
    localparam CLEAR    = 3'd1;
    localparam RUN      = 3'd2;
    localparam STORE    = 3'd3;
    localparam FINISHED = 3'd4;

    reg [2:0] state;
    reg [9:0] cnt_i;   // Loop qua 784 inputs (0..783)
    reg [5:0] cnt_j;   // Loop qua 64 neurons (0..63)

    // Pipeline delay 2 cycle cho MAC enable (khớp altsyncram latency)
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
            state       <= IDLE;
            cnt_i       <= 10'd0;
            cnt_j       <= 6'd0;
            oDone_l1    <= 1'b0;
            oCS_n_input <= 1'b1;
            oCS_n_w1    <= 1'b1;
            oCS_n_bias  <= 1'b1;
            oClear_mac  <= 1'b0;
            oCS_n_act   <= 1'b1;
            oWE_buf     <= 1'b0;
            oAddr_input <= 10'd0;
            oAddr_w1    <= 16'd0;
            oAddr_bias  <= 6'd0;
            oAddr_buf   <= 6'd0;
        end else begin
            case (state)
                IDLE: begin
                    oDone_l1 <= 1'b0;
                    if (iStart) begin
                        cnt_j <= 6'd0;
                        state <= CLEAR;
                    end
                end

                CLEAR: begin
                    // Chuẩn bị địa chỉ ban đầu cho neuron j
                    oAddr_input <= 10'd0;
                    oAddr_w1    <= {10'd0, cnt_j};  // i*64 + j = 0*64 + j
                    oAddr_bias  <= cnt_j;

                    oCS_n_input <= 1'b0;
                    oCS_n_w1    <= 1'b0;
                    oCS_n_bias  <= 1'b0;

                    oClear_mac  <= 1'b1;             // Reset accumulator
                    cnt_i       <= 10'd0;
                    state       <= RUN;
                end

                RUN: begin
                    oClear_mac  <= 1'b0;
                    oCS_n_input <= 1'b0;
                    oCS_n_w1    <= 1'b0;

                    // Gửi địa chỉ tiếp theo (prefetch cho pipeline)
                    if (cnt_i <= 10'd782) begin
                        oAddr_input <= cnt_i + 10'd1;
                        // addr_w1 = (cnt_i+1)*64 + cnt_j
                        oAddr_w1    <= ((cnt_i + 10'd1) << 6) + {10'b0, cnt_j};
                    end

                    // Chạy 784 + 2 (pipeline drain) = 786 cycles
                    if (cnt_i < (10'd784 + 10'd1)) begin
                        cnt_i <= cnt_i + 10'd1;
                    end else begin
                        oCS_n_input <= 1'b1;
                        oCS_n_w1    <= 1'b1;
                        cnt_i       <= 10'd0;
                        state       <= STORE;
                    end
                end

                STORE: begin
                    oCS_n_act <= 1'b0;    // Enable activation_relu
                    oAddr_buf <= cnt_j;   // Ghi vào hidden_buffer[j]
                    oWE_buf   <= 1'b1;
                    state     <= FINISHED;
                end

                FINISHED: begin
                    oWE_buf   <= 1'b0;
                    oCS_n_act <= 1'b1;
                    oCS_n_bias <= 1'b1;

                    if (cnt_j < 6'd63) begin
                        cnt_j <= cnt_j + 6'd1;
                        state <= CLEAR;    // Xử lý neuron tiếp theo
                    end else begin
                        oDone_l1 <= 1'b1;
                        state    <= IDLE;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule