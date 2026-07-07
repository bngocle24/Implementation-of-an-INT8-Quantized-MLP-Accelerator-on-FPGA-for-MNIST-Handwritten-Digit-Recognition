module decoder_hex (
    input        iClk,
    input        iRst_n,
    input  [3:0] bcd,
    output reg [6:0] seven_seg_decode
);

always @(posedge iClk or negedge iRst_n) begin
    if (!iRst_n)
        seven_seg_decode <= 7'b1111111;   
    else begin
        case (bcd)
            4'h0: seven_seg_decode <= 7'b1000000;
            4'h1: seven_seg_decode <= 7'b1111001;
            4'h2: seven_seg_decode <= 7'b0100100;
            4'h3: seven_seg_decode <= 7'b0110000;
            4'h4: seven_seg_decode <= 7'b0011001;
            4'h5: seven_seg_decode <= 7'b0010010;
            4'h6: seven_seg_decode <= 7'b0000010;
            4'h7: seven_seg_decode <= 7'b1111000;
            4'h8: seven_seg_decode <= 7'b0000000;
            4'h9: seven_seg_decode <= 7'b0010000;
            default: seven_seg_decode <= 7'b1111111;
        endcase
    end
end

endmodule
