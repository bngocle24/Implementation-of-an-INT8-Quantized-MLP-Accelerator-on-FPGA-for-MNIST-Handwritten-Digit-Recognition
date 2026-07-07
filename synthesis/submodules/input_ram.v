// =============================================================================
// input_ram.v — Dual-port RAM lưu ảnh đầu vào
//
// Port A: Nios II ghi 784 pixel (UINT8) qua Avalon-MM (write-only)
// Port B: Inference engine đọc pixel (read-only, registered output)
// Kích thước: 784 × 8-bit — infer M10K trên Cyclone V
//
// Không thay đổi so với đồ án cũ vì input vẫn là ảnh 28×28 MNIST
// =============================================================================

module input_ram #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 10,
    parameter DEPTH      = 784
)(
    input                        iClk,

    // Port A — Nios II write
    input                        iWE_a,
    input      [ADDR_WIDTH-1:0]  iAddr_a,
    input      [DATA_WIDTH-1:0]  iData_a,

    // Port B — Inference engine read (2-cycle latency, khớp với layer1_ctrl)
    input                        iCS_n_b,
    input      [ADDR_WIDTH-1:0]  iAddr_b,
    output reg [DATA_WIDTH-1:0]  oData_b
);

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    integer k;
    initial begin
        for (k = 0; k < DEPTH; k = k + 1)
            mem[k] = {DATA_WIDTH{1'b0}};
    end

    // Port A: Write
    always @(posedge iClk) begin
        if (iWE_a)
            mem[iAddr_a] <= iData_a;
    end

    // Port B: Read (2-cycle latency — dùng double register để khớp altsyncram)
    reg [DATA_WIDTH-1:0] q_reg;
    always @(posedge iClk) begin
        if (!iCS_n_b)
            q_reg <= mem[iAddr_b];
    end
    always @(posedge iClk) begin
        oData_b <= q_reg;
    end

endmodule