// =============================================================================
// w2_rom.v — Weight ROM cho Layer 2
//
// Lưu ma trận W2: 64 hidden × 10 outputs = 640 words × INT8
// Địa chỉ: addr = i*10 + j  (i=hidden index 0..63, j=output index 0..9)
// Thay đổi so với đồ án cũ: 128×10=1280 → 64×10=640 (Dense 128→64)
// ADDR_WIDTH = 10 vì 640 < 2^10 = 1024
// =============================================================================

module w2_rom #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 10,       // 2^10 = 1024 > 640
    parameter DEPTH      = 640       // 64 * 10
)(
    input                          iClk,
    input                          iChipSelect_n,
    input      [ADDR_WIDTH-1:0]    iAddr,
    output wire signed [DATA_WIDTH-1:0] oData
);

    altsyncram #(
        .operation_mode         ("ROM"),
        .width_a                (DATA_WIDTH),
        .widthad_a              (ADDR_WIDTH),
        .numwords_a             (DEPTH),
        .outdata_reg_a          ("CLOCK0"),
        .init_file              ("W2.mif"),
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