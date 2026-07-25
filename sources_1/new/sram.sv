// ============================================================================
// Module: sram
// Description: Simple 16-entry SRAM storing 24-bit RGB pixels.
// ============================================================================

module sram (
    input  logic        clk,
    
    // Write Interface
    input  logic        we,        // Write Enable (1 = write, 0 = idle)
    input  logic [3:0]  waddr,     // Write Address (0 to 15)
    input  logic [23:0] din,       // 24-bit Pixel Input (R, G, B)
    
    // Read Interface
    input  logic [3:0]  raddr,     // Read Address (0 to 15)
    output logic [23:0] dout       // 24-bit Pixel Output
);

    // Memory array: 16 entries, each 24 bits wide
    logic [23:0] mem [0:15];

    // Synchronous Write: Write pixel data on rising edge when write enable is high
    always_ff @(posedge clk) begin
        if (we) begin
            mem[waddr] <= din;
        end
    end

    // Combinational Read: Output immediately updates when raddr changes
    assign dout = mem[raddr];

endmodule