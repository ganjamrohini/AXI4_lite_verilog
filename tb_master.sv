`timescale 1ns/1ps
module tb_master;
    reg         aclk = 0, aresetn = 0;
    reg         cmd_start = 0, cmd_write = 0;
    reg  [3:0]  cmd_addr = 0;
    reg  [31:0] cmd_wdata = 0;
    reg  [3:0]  cmd_wstrb = 0;
    wire        cmd_busy, cmd_done;
    wire [31:0] cmd_rdata;
    wire [1:0]  cmd_resp;

    wire [3:0]  awaddr, araddr;
    wire        awvalid, awready, wvalid, wready, bvalid, bready, arvalid, arready, rvalid, rready;
    wire [31:0] wdata, rdata;
    wire [3:0]  wstrb;
    wire [1:0]  bresp, rresp;
    reg  [31:0] rd;

    axil_master m (.*);
    axil_slave #(.RAND_RDY(1)) s (.*);
    axi_chan_checker #(.W(4),  .NAME("AW")) chk_aw (aclk, aresetn, awvalid, awready, awaddr);
    axi_chan_checker #(.W(36), .NAME("W"))  chk_w  (aclk, aresetn, wvalid,  wready,  {wstrb, wdata});
    axi_chan_checker #(.W(2),  .NAME("B"))  chk_b  (aclk, aresetn, bvalid,  bready,  bresp);
    axi_chan_checker #(.W(4),  .NAME("AR")) chk_ar (aclk, aresetn, arvalid, arready, araddr);
    axi_chan_checker #(.W(34), .NAME("R"))  chk_r  (aclk, aresetn, rvalid,  rready,  {rresp, rdata});

    always #5 aclk = ~aclk;

    task do_write(input [3:0] a, input [31:0] d, input [3:0] st);
        begin
            @(posedge aclk);
            cmd_addr <= a; cmd_wdata <= d; cmd_wstrb <= st; cmd_write <= 1; cmd_start <= 1;
            @(posedge aclk);
            cmd_start <= 0;
            while (!cmd_done) @(posedge aclk);
            if (cmd_resp !== 2'b00) $display("ERROR: write resp = %b", cmd_resp);
        end
    endtask

    task do_read(input [3:0] a, output [31:0] d);
        begin
            @(posedge aclk);
            cmd_addr <= a; cmd_write <= 0; cmd_start <= 1;
            @(posedge aclk);
            cmd_start <= 0;
            while (!cmd_done) @(posedge aclk);
            d = cmd_rdata;
        end
    endtask

    task check(input [3:0] a, input [31:0] expected);
        begin
            do_read(a, rd);
            if (rd !== expected) $display("FAIL addr %h: got %h, expected %h", a, rd, expected);
            else                 $display("PASS addr %h = %h", a, rd);
        end
    endtask
        task write_expect(input [3:0] a, input [31:0] d, input [3:0] st, input [1:0] exp);
        begin
            @(posedge aclk);
            cmd_addr <= a; cmd_wdata <= d; cmd_wstrb <= st; cmd_write <= 1; cmd_start <= 1;
            @(posedge aclk);
            cmd_start <= 0;
            while (!cmd_done) @(posedge aclk);
            if (cmd_resp !== exp) $display("FAIL resp at %h: got %b expected %b", a, cmd_resp, exp);
            else                  $display("PASS resp at %h = %b", a, cmd_resp);
        end
    endtask

    initial begin
        repeat (3) @(posedge aclk);
        aresetn <= 1;
        repeat (2) @(posedge aclk);

        do_write(4'h0, 32'h11111111, 4'hF);
        do_write(4'h4, 32'h22222222, 4'hF);
        do_write(4'h8, 32'h33333333, 4'hF);
        write_expect(4'hC, 32'h44444444, 4'hF, 2'b10);   // expect SLVERR
        check(4'h0, 32'h11111111);
        check(4'h4, 32'h22222222);
        check(4'h8, 32'h33333333);
        check(4'hC, 32'hCAFE0003);                       // value did not change
        do_write(4'h0, 32'h000000AA, 4'b0001);    // byte-strobe test
        check(4'h0, 32'h111111AA);
        repeat (5) @(posedge aclk);    // add this line
        $finish;
    end
endmodule