// ============================================================================
// Module: sync_fifo
// Description: Simple 16-entry synchronous FIFO for 24-bit pixels.
// ============================================================================

module sync_fifo (
    input  logic        clk,
    input  logic        rst_n,

    // Write Interface (Producer Side)
    input  logic        wr_en,
    input  logic [23:0] din,
    output logic        full,

    // Read Interface (Consumer Side)
    input  logic        rd_en,
    output logic [23:0] dout,
    output logic        empty
);

    // Storage array for 16 pixels
    logic [23:0] fifo_mem [0:15];

    // Pointers (4 bits needed to index 0 to 15)
    logic [3:0] wr_ptr;
    logic [3:0] rd_ptr;

    // Counter (5 bits needed to store values from 0 up to 16)
    logic [4:0] count;

    // Status Flags
    assign empty = (count == 5'd0);
    assign full  = (count == 5'd16);

    // Combinational Data Output
    assign dout  = fifo_mem[rd_ptr];

    // Sequential Pointer & Storage Logic
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= 4'd0;
            rd_ptr <= 4'd0;
            count  <= 5'd0;
        end else begin
            
            // Scenario 1: Read and Write at the same time
            if (wr_en && !full && rd_en && !empty) begin
                fifo_mem[wr_ptr] <= din;
                wr_ptr           <= wr_ptr + 1'b1;
                rd_ptr           <= rd_ptr + 1'b1;
                // count stays the same because +1 -1 = 0
            end
            
            // Scenario 2: Write Only
            else if (wr_en && !full) begin
                fifo_mem[wr_ptr] <= din;
                wr_ptr           <= wr_ptr + 1'b1; // Note: fix typo if any
                count            <= count + 1'b1;
            end
            
            // Scenario 3: Read Only
            else if (rd_en && !empty) begin
                rd_ptr <= rd_ptr + 1'b1;
                count  <= count - 1'b1;
            end

        end
    end

endmodule