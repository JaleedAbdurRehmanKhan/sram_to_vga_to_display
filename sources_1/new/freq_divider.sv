// ============================================================================
// Module: freq_divider
// Description: Generates a single-cycle enable pulse every 4 clock cycles.
// ============================================================================

module freq_divider (
    input  logic clk,
    input  logic rst_n,
    output logic vga_enable
);

    // 2-bit counter to count from 0 to 3
    logic [1:0] count;

    // Sequential logic: Increment counter on every clock edge
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= 2'd0;
        end else begin
            count <= count + 1'b1;
        end
    end

    // Combinational logic: Assert enable pulse when counter reaches 3
    assign vga_enable = (count == 2'd3);

endmodule