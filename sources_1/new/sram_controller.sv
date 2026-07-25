// ============================================================================
// Module: sram_controller
// Description: Manages 16-entry SRAM read/write pointers and FIFO pushing.
// ============================================================================

module sram_controller (
    input  logic        clk,
    input  logic        rst_n,

    // Producer / Testbench Interface (Write Side)
    input  logic        prod_wr_en,
    input  logic [23:0] prod_din,
    output logic        prod_ready,

    // SRAM Hardware Interface
    output logic        sram_we,
    output logic [3:0]  sram_waddr,
    output logic [23:0] sram_din,
    output logic [3:0]  sram_raddr,
    input  logic [23:0] sram_dout,

    // FIFO Interface (Read Side)
    input  logic        fifo_full,
    output logic        fifo_wr_en,
    output logic [23:0] fifo_din
);

    // Internal Pointers and Counter
    logic [3:0] wr_ptr;
    logic [3:0] rd_ptr;
    logic [4:0] count;   // Needs 5 bits to count from 0 up to 16

    // Internal Handshake Conditions
    logic do_write;
    logic do_read;

    // ------------------------------------------------------------------------
    // Combinational Logic & Interface Wiring
    // ------------------------------------------------------------------------
    
    // We are ready for the producer ONLY if SRAM is not full
    assign prod_ready = (count != 5'd16);

    // A valid write happens if producer wants to write AND we are ready
    assign do_write   = prod_wr_en && prod_ready;

    // A valid read happens if we have data to give AND FIFO can accept it
    assign do_read    = (count != 5'd0) && (!fifo_full);

    // Connect wires to SRAM
    assign sram_we    = do_write;
    assign sram_waddr = wr_ptr;
    assign sram_din   = prod_din;
    assign sram_raddr = rd_ptr;

    // Connect wires to FIFO
    assign fifo_wr_en = do_read;
    assign fifo_din   = sram_dout; // Direct pass-through from SRAM read port

    // ------------------------------------------------------------------------
    // Sequential Pointer & Count Tracking
    // ------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= 4'd0;
            rd_ptr <= 4'd0;
            count  <= 5'd0;
        end else begin
            
            // Scenario 1: Simultaneous Write and Read
            if (do_write && do_read) begin
                wr_ptr <= wr_ptr + 1'b1;
                rd_ptr <= rd_ptr + 1'b1;
                // count stays the same (+1 write, -1 read)
            end 
            
            // Scenario 2: Write Only (SRAM filling up)
            else if (do_write) begin
                wr_ptr <= wr_ptr + 1'b1;
                count  <= count + 1'b1;
            end 
            
            // Scenario 3: Read Only (SRAM emptying into FIFO)
            else if (do_read) begin
                rd_ptr <= rd_ptr + 1'b1;
                count  <= count - 1'b1;
            end

        end
    end

endmodule