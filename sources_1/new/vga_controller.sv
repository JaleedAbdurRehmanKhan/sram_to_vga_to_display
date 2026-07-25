// ============================================================================
// Module: vga_controller
// Description: Reads 24-bit pixels from FIFO on vga_enable ticks and splits
//              them into 8-bit Red, Green, and Blue channels.
// ============================================================================

module vga_controller (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        vga_enable,    // From Frequency Divider (Module 3)

    // FIFO Interface (Input Side)
    input  logic        fifo_empty,
    input  logic [23:0] fifo_dout,
    output logic        fifo_rd_en,

    // Display Model Interface (Output Side)
    output logic [7:0]  red,
    output logic [7:0]  green,
    output logic [7:0]  blue,
    output logic        display_valid  // Tells display model when RGB data is valid
);

    // We consume a pixel ONLY when enable ticks AND FIFO has data
    assign fifo_rd_en = vga_enable && (!fifo_empty);

    // Sequential logic to register the RGB outputs and generate display_valid
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            red           <= 8'h00;
            green         <= 8'h00;
            blue          <= 8'h00;
            display_valid <= 1'b0;
        end else begin
            if (fifo_rd_en) begin
                // Slice the 24-bit pixel into three 8-bit colors
                red           <= fifo_dout[23:16];
                green         <= fifo_dout[15:8];
                blue          <= fifo_dout[7:0];
                display_valid <= 1'b1; // Pulse valid for 1 clock cycle
            end else begin
                // Keep colors stable, but drop the valid pulse so we don't double-count
                display_valid <= 1'b0;
            end
        end
    end

endmodule