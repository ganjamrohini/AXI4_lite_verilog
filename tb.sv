`timescale 1ns/1ps
module axi_chan_checker #(parameter W = 8, parameter NAME = "chan")(
    input wire         aclk,
    input wire         aresetn,
    input wire         valid,
    input wire         ready,
    input wire [W-1:0] payload
);
    reg         prev_valid   = 0;
    reg         prev_ready   = 0;
    reg         prev_resetn  = 0;
    reg [W-1:0] prev_payload = 0;

    always @(posedge aclk) begin
        if (!aresetn) begin
            // Rule 1: VALID must be LOW during reset
            if (valid === 1'b1)
                $display("%0t ERROR %0s: VALID high during reset", $time, NAME);
        end else if (prev_resetn && prev_valid && !prev_ready) begin
            // Rule 2: once VALID is up, it must stay up until READY
            if (valid !== 1'b1)
                $display("%0t ERROR %0s: VALID dropped before READY", $time, NAME);
            // Rule 3: payload must be stable while waiting
            if (payload !== prev_payload)
                $display("%0t ERROR %0s: payload changed while waiting", $time, NAME);
        end
        prev_valid   <= valid;
        prev_ready   <= ready;
        prev_payload <= payload;
        prev_resetn  <= aresetn;
    end
endmodule
module tb;
    reg         aclk = 0, aresetn = 0;
    reg  [3:0]  awaddr = 0, araddr = 0;
    reg         awvalid = 0, wvalid = 0, bready = 0, arvalid = 0, rready = 0;
    reg  [31:0] wdata = 0;
    reg  [3:0]  wstrb = 0;
    wire        awready, wready, arready, bvalid, rvalid;
    wire [1:0]  bresp, rresp;
    wire [31:0] rdata;
    reg  [31:0] rd;

    axil_slave dut (.*);
        axi_chan_checker #(.W(4),  .NAME("AW")) chk_aw (aclk, aresetn, awvalid, awready, awaddr);
    axi_chan_checker #(.W(36), .NAME("W"))  chk_w  (aclk, aresetn, wvalid,  wready,  {wstrb, wdata});
    axi_chan_checker #(.W(2),  .NAME("B"))  chk_b  (aclk, aresetn, bvalid,  bready,  bresp);
    axi_chan_checker #(.W(4),  .NAME("AR")) chk_ar (aclk, aresetn, arvalid, arready, araddr);
    axi_chan_checker #(.W(34), .NAME("R"))  chk_r  (aclk, aresetn, rvalid,  rready,  {rresp, rdata});

    always #5 aclk = ~aclk;

       task axil_write(input [3:0] a, input [31:0] d, input [3:0] s);
        reg aw_done, w_done;
        begin
            aw_done = 0; w_done = 0;
            @(posedge aclk);
            awaddr <= a; awvalid <= 1; wdata <= d; wstrb <= s; wvalid <= 1;
            // note: bready is NOT set here any more
            while (!(aw_done && w_done)) begin
                @(posedge aclk);
                if (awvalid && awready) begin awvalid <= 0; aw_done = 1; end
                if (wvalid  && wready ) begin wvalid  <= 0; w_done  = 1; end
            end

            repeat (5) @(posedge aclk);      // make the slave wait 5 cycles
            bready <= 1;
            @(posedge aclk);
            while (!(bvalid && bready)) @(posedge aclk);
            if (bresp !== 2'b00) $display("ERROR: BRESP=%b", bresp);
            bready <= 0;
        end
    endtask

    task axil_read(input [3:0] a, output [31:0] d);
        begin
            @(posedge aclk);
            araddr <= a; arvalid <= 1;
            // note: rready is NOT set here any more
            @(posedge aclk);
            while (!arready) @(posedge aclk);
            arvalid <= 0;

            repeat (5) @(posedge aclk);      // make the slave wait 5 cycles
            rready <= 1;
            @(posedge aclk);
            while (!(rvalid && rready)) @(posedge aclk);
            d = rdata;
            rready <= 0;
        end
    endtask
        task axil_write_dly(input [3:0] a, input [31:0] d, input [3:0] s,
                        input integer aw_dly, input integer w_dly);
        reg aw_done, w_done;
        integer cyc;
        begin
            aw_done = 0; w_done = 0; cyc = 0;
            @(posedge aclk);
            while (!(aw_done && w_done)) begin
                if (cyc == aw_dly) begin awaddr <= a; awvalid <= 1; end
                if (cyc == w_dly ) begin wdata <= d; wstrb <= s; wvalid <= 1; end
                @(posedge aclk);
                if (awvalid && awready) begin awvalid <= 0; aw_done = 1; end
                if (wvalid  && wready ) begin wvalid  <= 0; w_done  = 1; end
                cyc = cyc + 1;
            end
            repeat (5) @(posedge aclk);
            bready <= 1;
            @(posedge aclk);
            while (!(bvalid && bready)) @(posedge aclk);
            if (bresp !== 2'b00) $display("ERROR: BRESP=%b", bresp);
            bready <= 0;
        end
    endtask
    initial begin
        repeat (3) @(posedge aclk);
        aresetn <= 1;
        repeat (2) @(posedge aclk);

        axil_write(4'h0, 32'hDEADBEEF, 4'hF);
        axil_read (4'h0, rd);
        if (rd !== 32'hDEADBEEF) $display("FAIL full write: %h", rd);
        else                     $display("PASS full write");

        axil_write(4'h0, 32'h000000AA, 4'b0001);      // byte-strobe test
        axil_read (4'h0, rd);
        if (rd !== 32'hDEADBEAA) $display("FAIL strobe: %h", rd);
        else                     $display("PASS strobe");

        axil_write(4'h4, 32'h12345678, 4'hF);         // other register
        axil_read (4'h4, rd);
        if (rd !== 32'h12345678) $display("FAIL reg1: %h", rd);
        else                     $display("PASS reg1");
                axil_write_dly(4'h8, 32'hA5A5A5A5, 4'hF, 0, 4);   // address first, data 4 cycles later
        axil_read (4'h8, rd);
        if (rd !== 32'hA5A5A5A5) $display("FAIL aw-first: %h", rd);
        else                     $display("PASS aw-first");

        axil_write_dly(4'hC, 32'h5A5A5A5A, 4'hF, 4, 0);   // data first, address 4 cycles later
        axil_read (4'hC, rd);
        if (rd !== 32'h5A5A5A5A) $display("FAIL w-first: %h", rd);
        else                     $display("PASS w-first");
        $finish;
    end
endmodule