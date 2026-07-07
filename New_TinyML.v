// =============================================================================
// modulOne.v — Top-level FPGA module cho TinyML MLP MNIST
//
// Board: DE1-SoC / DE10 (Cyclone V)
// Hệ thống: Nios II + tinyml_avalon IP
// Kiến trúc MLP: Dense(784→64, ReLU) → Dense(64→10, argmax)
//
// Không thay đổi cấu trúc so với đồ án cũ — chỉ comment cập nhật kiến trúc
// =============================================================================

module New_TinyML (
    input          CLOCK_50,
    input  [0:0]   KEY,
    input  [15:0]  SW,
    output [15:0]  LEDR,

    output wire [3:0]  tinyml_out_pred,
    output wire        tinyml_out_done,
	 
    output [6:0] HEX0,
    output [6:0] HEX1,
    output [6:0] HEX2,
    output [6:0] HEX3,
    output [6:0] HEX4,
    output [6:0] HEX5
);

    wire [3:0]  pred_class;
    wire        pred_done;
	 
	wire [6:0] hex0_wire;
	wire [6:0] hex1_wire;
	wire [6:0] hex2_wire;
	wire [6:0] hex3_wire;
	wire [6:0] hex4_wire;
	wire [6:0] hex5_wire;

    // Nios II system (tạo từ Platform Designer / Qsys)
    // Bao gồm: Nios II, tinyml_avalon_0, JTAG UART, PIO
    system nios_system (
        .clk_clk                           (CLOCK_50),
        .reset_reset_n                     (KEY[0]),
        .tinyml_avalon_0_conduit_end_pred  (pred_class),
        .tinyml_avalon_0_conduit_end_done  (pred_done),
        .red_leds_0_conduit_end_export    (LEDR),
		  .switches_0_conduit_end_export    (SW),
        .hex_0_conduit_end_ohex0          (hex0_wire),          
        .hex_0_conduit_end_1_ohex1        (hex1_wire),        
        .hex_0_conduit_end_2_ohex2        (hex2_wire),        
        .hex_0_conduit_end_3_ohex3        (hex3_wire),        
        .hex_0_conduit_end_4_ohex4        (hex4_wire), 
		  .hex_0_conduit_end_5_ohex5        (hex5_wire)
    );

	assign HEX0 = hex0_wire;
	assign HEX1 = hex1_wire;
	assign HEX2 = hex2_wire;
	assign HEX3 = hex3_wire;
	assign HEX4 = hex4_wire;
	assign HEX5 = hex5_wire;
	 


endmodule