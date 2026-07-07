// =============================================================================
// tinyml_avalon.v — TinyML MLP Accelerator IP Core với Avalon-MM Slave Interface
//
// Kiến trúc: MLP Dense(784→64, ReLU) → Dense(64→10, argmax)
// (Thay thế đồ án cũ Dense(784→128) → Dense(128→10))
//
// Register Map (word-addressed, 32-bit):
//   Addr 0 (W): PIXEL_DATA — ghi pixel[7:0] vào input_ram[wr_ptr], wr_ptr++
//   Addr 0 (R): RESULT     — {28'b0, pred_class[3:0]}
//   Addr 1 (W): CTRL       — bit[0]=start, bit[1]=reset wr_ptr về 0
//   Addr 1 (R): STATUS     — {30'b0, busy, done}
//   Addr 2 (W): WR_PTR     — set wr_ptr = writedata[9:0]
//   Addr 2 (R): WR_PTR     — đọc wr_ptr hiện tại
//
// Quy trình Nios II:
//   1. write CTRL = 0x02    (reset wr_ptr)
//   2. loop 784: write PIXEL_DATA = pixel[i]
//   3. write CTRL = 0x01    (start inference)
//   4. poll STATUS đến bit[0]=1 (done)
//   5. read RESULT → pred_class (0..9)
// =============================================================================

module tinyml_avalon (
    input         iClk,
    input         iReset_n,
    input         iChipSelect_n,
    input         iRead_n,
    input         iWrite_n,
    input  [1:0]  iAddress,
    input  [31:0] iData,
    output reg [31:0] oData,
    output        oIrq,
    output [3:0]  oPred_export,
    output        oDone_export
);

// ── Internal signals ────────────────────────────────────────────────────────
reg [9:0]  wr_ptr;
reg        start_pulse;
wire       done;
wire [3:0] pred_class;

reg        busy;
reg        done_latch;

reg [1:0]  t_state;
reg        start_l1, start_l2;

// ── Input RAM (784 × UINT8) ─────────────────────────────────────────────────
reg        ram_we;
reg [9:0]  ram_wr_addr;
reg [7:0]  ram_wr_data;

wire [9:0] inf_addr_input;
wire       inf_cs_n_input;
wire [7:0] inf_input_data;

input_ram u_input_ram (
    .iClk     (iClk),
    .iWE_a    (ram_we),
    .iAddr_a  (ram_wr_addr),
    .iData_a  (ram_wr_data),
    .iCS_n_b  (inf_cs_n_input),
    .iAddr_b  (inf_addr_input),
    .oData_b  (inf_input_data)
);

// ── Layer 1: Dense(784 → 64, ReLU) ─────────────────────────────────────────
wire       l1_done;
wire [5:0] l1_addr_buf;           // 6-bit (0..63)
wire       l1_we_buf;
wire signed [7:0] l1_act_out;     // INT8

layer1_top u_l1 (
    .iClk        (iClk),
    .iReset_n    (iReset_n),
    .iStart      (start_l1),
    .oDone_l1    (l1_done),
    .oAddr_input (inf_addr_input),
    .oCS_n_input (inf_cs_n_input),
    .iInput_data (inf_input_data),
    .oAddr_buf   (l1_addr_buf),
    .oWE_buf     (l1_we_buf),
    .oAct_out    (l1_act_out)
);

// ── Hidden Buffer (64 × INT8) ───────────────────────────────────────────────
wire [5:0]        l2_addr_hidden;  // 6-bit
wire              l2_cs_n_hidden;
wire signed [7:0] hidden_data;

hidden_buffer u_buf (
    .iClk      (iClk),
    .iWE       (l1_we_buf),
    .iAddr_wr  (l1_addr_buf),
    .iData_in  (l1_act_out),
    .iCS_n_rd  (l2_cs_n_hidden),
    .iAddr_rd  (l2_addr_hidden),
    .oData_out (hidden_data)
);

// ── Layer 2: Dense(64 → 10) + argmax ───────────────────────────────────────
wire l2_done;

layer2_top u_l2 (
    .iClk         (iClk),
    .iReset_n     (iReset_n),
    .iStart       (start_l2),
    .iHidden_data (hidden_data),
    .oAddr_hidden (l2_addr_hidden),
    .oCS_n_hidden (l2_cs_n_hidden),
    .oDone_l2     (l2_done),
    .oPred_class  (pred_class)
);

// ── Top-level Inference FSM ─────────────────────────────────────────────────
localparam T_IDLE = 2'd0;
localparam T_L1   = 2'd1;
localparam T_L2   = 2'd2;
localparam T_DONE = 2'd3;

assign done = (t_state == T_DONE);
assign oIrq = done_latch;

always @(posedge iClk or negedge iReset_n) begin
    if (!iReset_n) begin
        t_state    <= T_IDLE;
        start_l1   <= 1'b0;
        start_l2   <= 1'b0;
        busy       <= 1'b0;
        done_latch <= 1'b0;
    end else begin
        start_l1 <= 1'b0;
        start_l2 <= 1'b0;

        case (t_state)
        T_IDLE: begin
            if (start_pulse) begin
                start_l1   <= 1'b1;
                busy       <= 1'b1;
                done_latch <= 1'b0;
                t_state    <= T_L1;
            end
        end
        T_L1: begin
            if (l1_done) begin
                start_l2 <= 1'b1;
                t_state  <= T_L2;
            end
        end
        T_L2: begin
            if (l2_done) begin
                t_state <= T_DONE;
            end
        end
        T_DONE: begin
            busy       <= 1'b0;
            done_latch <= 1'b1;
            t_state    <= T_IDLE;
        end
        endcase
    end
end

// ── Avalon-MM Write ─────────────────────────────────────────────────────────
always @(posedge iClk or negedge iReset_n) begin
    if (!iReset_n) begin
        wr_ptr      <= 10'd0;
        start_pulse <= 1'b0;
        ram_we      <= 1'b0;
    end else begin
        start_pulse <= 1'b0;
        ram_we      <= 1'b0;

        if (~iChipSelect_n && ~iWrite_n) begin
            case (iAddress)
                2'd0: begin
                    ram_we      <= 1'b1;
                    ram_wr_addr <= wr_ptr;
                    ram_wr_data <= iData[7:0];
                    if (wr_ptr < 10'd783)
                        wr_ptr <= wr_ptr + 10'd1;
                end
                2'd1: begin
                    if (iData[0]) start_pulse <= 1'b1;
                    if (iData[1]) wr_ptr <= 10'd0;
                end
                2'd2: begin
                    wr_ptr <= iData[9:0];
                end
                default: ;
            endcase
        end
    end
end

// ── Avalon-MM Read ──────────────────────────────────────────────────────────
always @(posedge iClk or negedge iReset_n) begin
    if (!iReset_n) begin
        oData <= 32'd0;
    end else begin
        if (~iChipSelect_n && ~iRead_n) begin
            case (iAddress)
                2'd0: oData <= {28'b0, pred_class};
                2'd1: oData <= {30'b0, busy, done_latch};
                2'd2: oData <= {22'b0, wr_ptr};
                default: oData <= 32'd0;
            endcase
        end
    end
end

assign oPred_export = pred_class;
assign oDone_export = done_latch;

endmodule