// =============================================================================
// w1_rom.v — Weight ROM cho Layer 1
//
// Lưu ma trận W1: 784 inputs × 64 neurons = 50,176 words × INT8
// Địa chỉ: addr = i*64 + j  (i=input index 0..783, j=neuron index 0..63)
// Thay đổi so với đồ án cũ: 784×128=100352 → 784×64=50176 (Dense 128→64)
//
// Dùng altsyncram M10K trên Cyclone V, khởi tạo từ W1.mif
// ADDR_WIDTH = 16 vì 50176 < 2^16 = 65536
// =============================================================================

module w1_rom #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 16,       // 2^16 = 65536 > 50176
    parameter DEPTH      = 50176     // 784 * 64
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
        .init_file              ("W1.mif"),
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