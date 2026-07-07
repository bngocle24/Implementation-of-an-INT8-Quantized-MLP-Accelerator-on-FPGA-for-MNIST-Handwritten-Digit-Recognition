// =============================================================================
// mac.v — Multiply-Accumulate (MAC)
// iA: signed 16-bit (Layer1: zero-extended pixel UINT8, Layer2: sign-extended INT8)
// iB: signed  8-bit (weight INT8)
// Product: 24-bit signed → accumulate into 32-bit
// Dùng chung cho cả Layer1 và Layer2
// =============================================================================

module mac (
    input iClk,
    input iReset_n,
    input iChipSelect_n,
    input iClear,
    input signed [15:0] iA,    // INT16 (pixel hoặc activation)
    input signed  [7:0] iB,    // INT8  (weight)

    output reg signed [31:0] oResult
);
    wire signed [23:0] product;
    assign product = iA * iB;

    always @(posedge iClk, negedge iReset_n) begin
        if (!iReset_n)
            oResult <= 32'sd0;
        else if (iClear)
            oResult <= 32'sd0;
        else if (!iChipSelect_n)
            oResult <= oResult + product;
    end
endmodule