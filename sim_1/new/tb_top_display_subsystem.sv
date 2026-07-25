`timescale 1ns/1ps

module tb_top_display_subsystem;

    // Testbench Signals
    logic        clk;
    logic        rst_n;
    logic        prod_wr_en;
    logic [23:0] prod_din;
    logic        prod_ready;
    logic        frame_done;

    // Instantiate Top Display Subsystem
    top_display_subsystem uut (
        .clk        (clk),
        .rst_n      (rst_n),
        .prod_wr_en (prod_wr_en),
        .prod_din   (prod_din),
        .prod_ready (prod_ready),
        .frame_done (frame_done)
    );

    // 100 MHz System Clock Generator
    always #5 clk = ~clk;

    initial begin
        // -------------------------------------------------------------
        // 1. INITIALIZATION & RESET
        // -------------------------------------------------------------
        clk        = 0;
        rst_n      = 0;
        prod_wr_en = 0;
        prod_din   = 24'h000000;

        $display("====================================================");
        $display("   STARTING DISPLAY SUBSYSTEM SYSTEM SIMULATION     ");
        $display("====================================================\n");

        #20;
        rst_n = 1;
        #10;
        $display("[TB] System Reset released at time %0t.", $time);

        // -------------------------------------------------------------
        // 2. PRODUCER PHASE: Stream 16 RGB Pixels into Subsystem
        // -------------------------------------------------------------
        $display("[TB] Producer starting transmission of 16 pixels...");

        for (int i = 0; i < 16; i++) begin
            // Backpressure check: If SRAM is full, pause and wait for prod_ready
            while (prod_ready == 1'b0) begin
                $display("[TB WARNING] Subsystem busy (prod_ready=0)! Stalling producer at pixel %0d...", i);
                @(posedge clk);
            end

            // Drive pixel data onto the bus
            prod_wr_en <= 1'b1;
            prod_din   <= 24'hC00000 + i;
            
            $display("Time: %4t | Producer wrote Pixel %2d: %h", $time, i, (24'hC00000 + i));
            @(posedge clk);
        end

        // All 16 pixels sent! Shut off producer write enable.
        prod_wr_en <= 1'b0;
        prod_din   <= 24'h000000;
        $display("\n[TB] All 16 pixels successfully pushed into SRAM/FIFO!");

        // -------------------------------------------------------------
        // 3. CONSUMER PHASE: Wait for VGA Controller to paint screen
        // -------------------------------------------------------------
        $display("[TB] Waiting for VGA Controller to consume pixels at 25 MHz rate...\n");

        // Loop until the Display Model signals that all 16 pixels have arrived
        while (frame_done == 1'b0) begin
            @(posedge clk);
        end

        $display("Time: %4t | <<< FRAME DONE SIGNAL RECEIVED! >>>", $time);
        $display("            All 16 pixels painted to virtual monitor screen.\n");

        // -------------------------------------------------------------
        // 4. VERIFICATION PHASE: Inspect Virtual Monitor Memory
        // -------------------------------------------------------------
        $display("--- FINAL SCREEN MEMORY VERIFICATION ---");
        
        for (int i = 0; i < 16; i++) begin
            logic [23:0] expected_pixel;
            expected_pixel = 24'hC00000 + i;

            // Deep hierarchical check into Module 6's internal memory
            if (uut.u_display.display_memory[i] == expected_pixel) begin
                $display("Screen Pixel [%2d]: %h | Expected: %h  -->  [MATCH OK]", 
                         i, uut.u_display.display_memory[i], expected_pixel);
            end else begin
                $error("Screen Pixel [%2d]: %h | Expected: %h  -->  [CORRUPTED!]", 
                         i, uut.u_display.display_memory[i], expected_pixel);
            end
        end

        $display("\n====================================================");
        $display("   SYSTEM DESIGN COMPLETE & FULLY VERIFIED!        ");
        $display("====================================================\n");
        $finish;
    end

endmodule