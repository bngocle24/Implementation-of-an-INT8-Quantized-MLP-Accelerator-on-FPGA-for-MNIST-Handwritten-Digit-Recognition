// =============================================================================
// argmax.v
// Combinatorial argmax over 10 INT32 values (z2[0..9])
// Returns index of maximum value as 4-bit output (0..9) = predicted digit
// =============================================================================

module argmax (
    input  signed [31:0] iZ2_0,
    input  signed [31:0] iZ2_1,
    input  signed [31:0] iZ2_2,
    input  signed [31:0] iZ2_3,
    input  signed [31:0] iZ2_4,
    input  signed [31:0] iZ2_5,
    input  signed [31:0] iZ2_6,
    input  signed [31:0] iZ2_7,
    input  signed [31:0] iZ2_8,
    input  signed [31:0] iZ2_9,
    output reg [3:0] oClass
);

reg signed [31:0] max_val;

always @(*) begin
    max_val = iZ2_0;
    oClass  = 4'd0;

    if (iZ2_1 > max_val) begin max_val = iZ2_1; oClass = 4'd1; end
    if (iZ2_2 > max_val) begin max_val = iZ2_2; oClass = 4'd2; end
    if (iZ2_3 > max_val) begin max_val = iZ2_3; oClass = 4'd3; end
    if (iZ2_4 > max_val) begin max_val = iZ2_4; oClass = 4'd4; end
    if (iZ2_5 > max_val) begin max_val = iZ2_5; oClass = 4'd5; end
    if (iZ2_6 > max_val) begin max_val = iZ2_6; oClass = 4'd6; end
    if (iZ2_7 > max_val) begin max_val = iZ2_7; oClass = 4'd7; end
    if (iZ2_8 > max_val) begin max_val = iZ2_8; oClass = 4'd8; end
    if (iZ2_9 > max_val) begin max_val = iZ2_9; oClass = 4'd9; end
end

endmodule