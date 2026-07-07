// =============================================================================
// bias_rom.v — Bias ROM cho Layer 1
//
// Lưu bias b1: 64 neurons × INT32
// Thay đổi so với đồ án cũ: DEPTH 128 → 64 (Dense 128→64), ADDR_WIDTH 7→6
// Khởi tạo từ b1.mif
// =============================================================================

module bias_rom #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 6,        // 2^6 = 64
    parameter DEPTH      = 64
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
        .init_file              ("b1.mif"),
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