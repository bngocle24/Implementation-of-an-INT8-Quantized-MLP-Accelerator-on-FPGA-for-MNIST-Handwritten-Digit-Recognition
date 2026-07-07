// activation_relu.v — ĐÃ CHỈNH THEO PYTHON MỚI
module activation_relu (
    input iChipSelect_n,
    input signed [31:0] iMac,     // MAC output INT32
    input signed [31:0] iBias,    // Bias INT32
    output signed [7:0] oData     // INT8
);

    // Tham số này sẽ được thay bằng giá trị từ Python (mlp_params.h)
    localparam SHIFT = 12;         // ←←←← BẠN PHẢI THAY BẰNG GIÁ TRỊ PYTHON IN RA

    wire signed [31:0] sum;
    assign sum = iMac + iBias;

    // PYTHON DÙNG: z1 >> SHIFT   (không +8)
    wire signed [31:0] shifted;
    assign shifted = sum >>> SHIFT;          // ←←←← THAY ĐỔI Ở ĐÂY

    wire signed [7:0] clamped;
    assign clamped = (shifted > 32'sd127)  ? 8'sd127 :
                     (shifted < -32'sd128) ? -8'sd128 : shifted[7:0];

    wire signed [7:0] activated;
    assign activated = (clamped >= 8'sd0) ? clamped : 8'sd0;

    assign oData = (!iChipSelect_n) ? activated : 8'sd0;
endmodule