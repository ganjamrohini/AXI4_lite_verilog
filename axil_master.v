module axil_master #(
    parameter ADDR_W = 4,
    parameter DATA_W = 32
)(
    input  wire                  aclk,
    input  wire                  aresetn,
    // Simple command interface (from the user / testbench)
    input  wire                  cmd_start,     // 1-cycle pulse
    input  wire                  cmd_write,     // 1 = write, 0 = read
    input  wire [ADDR_W-1:0]     cmd_addr,
    input  wire [DATA_W-1:0]     cmd_wdata,
    input  wire [DATA_W/8-1:0]   cmd_wstrb,
    output wire                  cmd_busy,
    output reg                   cmd_done,      // 1-cycle pulse when finished
    output reg  [DATA_W-1:0]     cmd_rdata,
    output reg  [1:0]            cmd_resp,
    // AXI4-Lite write request
    output reg  [ADDR_W-1:0]     awaddr,
    output reg                   awvalid,
    input  wire                  awready,
    // AXI4-Lite write data
    output reg  [DATA_W-1:0]     wdata,
    output reg  [DATA_W/8-1:0]   wstrb,
    output reg                   wvalid,
    input  wire                  wready,
    // AXI4-Lite write response
    input  wire [1:0]            bresp,
    input  wire                  bvalid,
    output reg                   bready,
    // AXI4-Lite read request
    output reg  [ADDR_W-1:0]     araddr,
    output reg                   arvalid,
    input  wire                  arready,
    // AXI4-Lite read data
    input  wire [DATA_W-1:0]     rdata,
    input  wire [1:0]            rresp,
    input  wire                  rvalid,
    output reg                   rready
);
    localparam IDLE  = 3'd0,
               WR    = 3'd1,   // AW and W in flight
               WRESP = 3'd2,   // waiting for B
               RA    = 3'd3,   // AR in flight
               RD    = 3'd4;   // waiting for R

    reg [2:0] state;
    assign cmd_busy = (state != IDLE);

    always @(posedge aclk) begin
        if (!aresetn) begin
            state    <= IDLE;
            awvalid  <= 1'b0;  wvalid <= 1'b0;  bready <= 1'b0;
            arvalid  <= 1'b0;  rready <= 1'b0;
            cmd_done <= 1'b0;  cmd_rdata <= {DATA_W{1'b0}};  cmd_resp <= 2'b00;
            awaddr   <= {ADDR_W{1'b0}};  araddr <= {ADDR_W{1'b0}};
            wdata    <= {DATA_W{1'b0}};  wstrb  <= {(DATA_W/8){1'b0}};
        end else begin
            cmd_done <= 1'b0;                       // default: pulse lasts 1 cycle

            case (state)
                IDLE: if (cmd_start) begin
                    if (cmd_write) begin
                        awaddr  <= cmd_addr;   awvalid <= 1'b1;
                        wdata   <= cmd_wdata;  wstrb   <= cmd_wstrb;  wvalid <= 1'b1;
                        state   <= WR;
                    end else begin
                        araddr  <= cmd_addr;   arvalid <= 1'b1;
                        state   <= RA;
                    end
                end

                WR: begin
                    // Track the two handshakes independently
                    if (awvalid && awready) awvalid <= 1'b0;
                    if (wvalid  && wready ) wvalid  <= 1'b0;
                    // Move on when both are finished (including this cycle)
                    if ((!awvalid || awready) && (!wvalid || wready)) begin
                        bready <= 1'b1;
                        state  <= WRESP;
                    end
                end

                WRESP: if (bvalid && bready) begin
                    bready   <= 1'b0;
                    cmd_resp <= bresp;
                    cmd_done <= 1'b1;
                    state    <= IDLE;
                end

                RA: if (arvalid && arready) begin
                    arvalid <= 1'b0;
                    rready  <= 1'b1;
                    state   <= RD;
                end

                RD: if (rvalid && rready) begin
                    rready    <= 1'b0;
                    cmd_rdata <= rdata;
                    cmd_resp  <= rresp;
                    cmd_done  <= 1'b1;
                    state     <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule