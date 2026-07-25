// ============================================================================
// Module: display_model
// Description: A virtual monitor sink that captures 8-bit R, G, B channels,
//              reconstructs 24-bit pixels, and stores 16 pixels into screen memory.
// ============================================================================

module display_model (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       display_valid, // 1-cycle pulse from VGA Controller
    input  logic [7:0] red,
    input  logic [7:0] green,
    input  logic [7:0] blue,
    output logic       frame_done     // Goes high when all 16 pixels are received
);

    // Screen memory array: Holds 16 pixels of 24-bit RGB color
    logic [23:0] display_memory [0:15];

    // Pointer to current screen position (0 to 15)
    logic [3:0] pixel_index;

    // Counter to track total pixels received (needs 5 bits to store the number 16)
    logic [4:0] pixel_count;

    // Combinational Flag: Screen is done painting when 16 pixels arrive
    assign frame_done = (pixel_count == 5'd16);

    // Sequential Logic: Store incoming pixels and advance screen pointer
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_index <= 4'd0;
            pixel_count <= 5'd0;
        end else if (display_valid && !frame_done) begin
            
            // Reconstruct 24-bit pixel using concatenation and store in memory
            display_memory[pixel_index] <= {red, green, blue};
            
            // Advance screen pointers
            pixel_index <= pixel_index + 1'b1;
            pixel_count <= pixel_count + 1'b1;
            
        end
    end

endmodule