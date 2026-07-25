// ============================================================================
// Module: top_display_subsystem
// Description: Master wrapper integrating SRAM, FIFO, Controllers, Divider, 
//              and Display Model into a complete streaming display subsystem.
// ============================================================================

module top_display_subsystem (
    input  logic        clk,
    input  logic        rst_n,

    // Producer / Testbench Interface
    input  logic        prod_wr_en,
    input  logic [23:0] prod_din,
    output logic        prod_ready,

    // System Status Output
    output logic        frame_done
);

    // ------------------------------------------------------------------------
    // Internal Interconnect Wires
    // ------------------------------------------------------------------------

    // SRAM Bus Wires
    logic        sram_we;
    logic [3:0]  sram_waddr;
    logic [23:0] sram_din;
    logic [3:0]  sram_raddr;
    logic [23:0] sram_dout;

    // FIFO Bus Wires
    logic        fifo_wr_en;
    logic [23:0] fifo_din;
    logic        fifo_full;
    logic        fifo_rd_en;
    logic [23:0] fifo_dout;
    logic        fifo_empty;

    // Timing and Display Wires
    logic        vga_enable;
    logic        display_valid;
    logic [7:0]  red;
    logic [7:0]  green;
    logic [7:0]  blue;

    // ------------------------------------------------------------------------
    // Module Instantiations
    // ------------------------------------------------------------------------

    // Module 1: The Frame Buffer SRAM
    sram u_sram (
        .clk   (clk),
        .we    (sram_we),
        .waddr (sram_waddr),
        .din   (sram_din),
        .raddr (sram_raddr),
        .dout  (sram_dout)
    );

    // Module 2: The Rate-Matching FIFO Buffer
    sync_fifo u_fifo (
        .clk   (clk),
        .rst_n (rst_n),
        .wr_en (fifo_wr_en),
        .din   (fifo_din),
        .full  (fifo_full),
        .rd_en (fifo_rd_en),
        .dout  (fifo_dout),
        .empty (fifo_empty)
    );

    // Module 3: The Slow Clock Tick Generator
    freq_divider u_divider (
        .clk        (clk),
        .rst_n      (rst_n),
        .vga_enable (vga_enable)
    );

    // Module 4: The SRAM Read/Write Controller
    sram_controller u_sram_ctrl (
        .clk        (clk),
        .rst_n      (rst_n),
        .prod_wr_en (prod_wr_en),
        .prod_din   (prod_din),
        .prod_ready (prod_ready),
        .sram_we    (sram_we),
        .sram_waddr (sram_waddr),
        .sram_din   (sram_din),
        .sram_raddr (sram_raddr),
        .sram_dout  (sram_dout),
        .fifo_full  (fifo_full),
        .fifo_wr_en (fifo_wr_en),
        .fifo_din   (fifo_din)
    );

    // Module 5: The VGA Consumer & RGB Slicer
    vga_controller u_vga_ctrl (
        .clk           (clk),
        .rst_n         (rst_n),
        .vga_enable    (vga_enable),
        .fifo_empty    (fifo_empty),
        .fifo_dout     (fifo_dout),
        .fifo_rd_en    (fifo_rd_en),
        .red           (red),
        .green         (green),
        .blue          (blue),
        .display_valid (display_valid)
    );

    // Module 6: The Virtual Monitor Sink
    display_model u_display (
        .clk           (clk),
        .rst_n         (rst_n),
        .display_valid (display_valid),
        .red           (red),
        .green         (green),
        .blue          (blue),
        .frame_done    (frame_done)
    );

endmodule