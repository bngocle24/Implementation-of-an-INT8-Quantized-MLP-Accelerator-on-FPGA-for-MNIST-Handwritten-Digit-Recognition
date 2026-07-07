// =============================================================================
// bias2_rom.v — Bias ROM cho Layer 2
//
// FILE MỚI — Đồ án cũ Layer 2 không có bias.
// Model Kaggle Dense(10, activation='softmax') có bias b2: 10 neurons × INT32
// Thêm bias vào Layer 2 cải thiện accuracy đáng kể.
//
// Lưu bias b2: 10 neurons × INT32, khởi tạo từ b2.mif
// ADDR_WIDTH = 4 vì 2^4 = 16 > 10
// =============================================================================

module bias2_rom #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 4,        // 2^4 = 16 >= 10
    parameter DEPTH      = 10
)(
    input                              iClk,
    input                              iChipSelect_n,
    input      [ADDR_WIDTH-1:0]        iAddr,
    output wire signed [DATA_WIDTH-1:0] oData
);

    altsyncram #(
        .operation_mode         ("ROM"),
        .width_a                (DATA_WIDTH),
        .widthad_a              (ADDR_WIDTH),
        .numwords_a             (DEPTH),
        .outdata_reg_a          ("CLOCK0"),
        .init_file              ("b2.mif"),
        .intended_device_family ("Cyclone V"),
        .lpm_type               ("altsyncram"),
        .ram_block_type         ("M10K")
    ) u_rom (
        .clock0         (iClk),
        .address_a      (iAddr),
        .q_a            (oData),
        .clocken0       (~iChipSelect_n),
        .aclr0          (1'b0),
        .aclr1          (1'b0),
        .address_b      (1'b1),
        .addressstall_a (1'b0),
        .addressstall_b (1'b0),
        .byteena_a      (1'b1),
        .byteena_b      (1'b1),
        .clock1         (1'b1),
        .clocken1       (1'b1),
        .clocken2       (1'b1),
        .clocken3       (1'b1),
        .data_a         ({DATA_WIDTH{1'b0}}),
        .data_b         (1'b0),
        .rden_a         (1'b1),
        .rden_b         (1'b1),
        .wren_a         (1'b0),
        .wren_b         (1'b0),
        .eccstatus      ()
    );

endmodule