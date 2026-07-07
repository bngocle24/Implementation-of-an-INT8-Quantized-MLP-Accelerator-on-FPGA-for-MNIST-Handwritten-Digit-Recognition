module HEX(
    input iClk,
    input iRst_n,
    input iChipSelect,
    input [2:0] iAddress,
    input iWrite,
    input [31:0] iWriteData,
    output reg [6:0] oHex0,
    output reg [6:0] oHex1,
    output reg [6:0] oHex2,
    output reg [6:0] oHex3,
    output reg [6:0] oHex4,
    output reg [6:0] oHex5
);

// Lưu giá trị số thô cho từng HEX (4 bit)
reg [3:0] hex_val [0:5];

// Ghi giá trị từ Avalon bus
always @(posedge iClk or negedge iRst_n) begin
    if (!iRst_n) begin
        hex_val[0] <= 4'd0;
        hex_val[1] <= 4'd0;
        hex_val[2] <= 4'd0;
        hex_val[3] <= 4'd0;
        hex_val[4] <= 4'd0;
        hex_val[5] <= 4'd0;
    end
    else if (iChipSelect && iWrite) begin
        case (iAddress)
            3'd0: hex_val[0] <= iWriteData[3:0];
            3'd1: hex_val[1] <= iWriteData[3:0];
            3'd2: hex_val[2] <= iWriteData[3:0];
            3'd3: hex_val[3] <= iWriteData[3:0];
            3'd4: hex_val[4] <= iWriteData[3:0];
            3'd5: hex_val[5] <= iWriteData[3:0];
            default: ;
        endcase
    end
end

// Decode HEX0
always @(*) begin
    case (hex_val[0])
        4'h0: oHex0 = 7'b1000000;
        4'h1: oHex0 = 7'b1111001;
        4'h2: oHex0 = 7'b0100100;
        4'h3: oHex0 = 7'b0110000;
        4'h4: oHex0 = 7'b0011001;
        4'h5: oHex0 = 7'b0010010;
        4'h6: oHex0 = 7'b0000010;
        4'h7: oHex0 = 7'b1111000;
        4'h8: oHex0 = 7'b0000000;
        4'h9: oHex0 = 7'b0010000;
        default: oHex0 = 7'b1111111;
    endcase
end



// Decode HEX2
always @(*) begin
    case (hex_val[2])
        4'h0: oHex2 = 7'b1000000;
        4'h1: oHex2 = 7'b1111001;
        4'h2: oHex2 = 7'b0100100;
        4'h3: oHex2 = 7'b0110000;
        4'h4: oHex2 = 7'b0011001;
        4'h5: oHex2 = 7'b0010010;
        4'h6: oHex2 = 7'b0000010;
        4'h7: oHex2 = 7'b1111000;
        4'h8: oHex2 = 7'b0000000;
        4'h9: oHex2 = 7'b0010000;
        default: oHex2 = 7'b1111111;
    endcase
end


// Tắt tất cả HEX không dùng
always @(*) begin
    oHex1 = 7'b1000111;   // hiện L (Label)
    oHex3 = 7'b0001100;   // hiện P (Predicted)
    oHex4 = 7'b1111111;   // tắt HEX4
    oHex5 = 7'b1111111;   // tắt HEX5
end


endmodule