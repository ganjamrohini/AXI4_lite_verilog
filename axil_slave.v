module axil_slave #(
    parameter RAND_RDY = 0,
    parameter ADDR_W = 4,      // 4 x 32-bit registers, index = addr[3:2]
    parameter DATA_W = 32
)(
    input  wire                  aclk,
    input  wire                  aresetn,
    // Write request
    input  wire [ADDR_W-1:0]     awaddr,
    input  wire                  awvalid,
    output wire                  awready,
    // Write data
    input  wire [DATA_W-1:0]     wdata,
    input  wire [DATA_W/8-1:0]   wstrb,
    input  wire                  wvalid,
    output wire                  wready,
    // Write response
    output reg  [1:0]            bresp,
    output reg                   bvalid,
    input  wire                  bready,
    // Read request
    input  wire [ADDR_W-1:0]     araddr,
    input  wire                  arvalid,
    output wire                  arready,
    // Read data
    output reg  [DATA_W-1:0]     rdata,
    output reg  [1:0]            rresp,
    output reg                   rvalid,
    input  wire                  rready
);
    reg [DATA_W-1:0]   regs [0:3];
    reg                aw_got, w_got;
    reg [ADDR_W-1:0]   awaddr_q;
    reg [DATA_W-1:0]   wdata_q;
    reg [DATA_W/8-1:0] wstrb_q;
    integer i;
    reg [7:0] lfsr;
    always @(posedge aclk) begin
        if (!aresetn) lfsr <= 8'hA5;
        else          lfsr <= {lfsr[6:0], lfsr[7] ^ lfsr[5] ^ lfsr[4] ^ lfsr[3]};
    end
    wire gate_aw = RAND_RDY ? lfsr[0] : 1'b1;
    wire gate_w  = RAND_RDY ? lfsr[1] : 1'b1;
    wire gate_ar = RAND_RDY ? lfsr[2] : 1'b1;
    // READY depends only on registered state
    assign awready = ~aw_got & ~bvalid & gate_aw;
    assign wready  = ~w_got  & ~bvalid & gate_w;
    assign arready = ~rvalid & gate_ar;

    // ---------------- Write path ----------------
    always @(posedge aclk) begin
        if (!aresetn) begin
            aw_got <= 1'b0;  w_got <= 1'b0;
            bvalid <= 1'b0;  bresp <= 2'b00;
            awaddr_q <= {ADDR_W{1'b0}};
            wdata_q  <= {DATA_W{1'b0}};
            wstrb_q  <= {(DATA_W/8){1'b0}};
            for (i = 0; i < 4; i = i + 1) regs[i] <= {DATA_W{1'b0}};
            regs[3] <= 32'hCAFE0003;     // read-only register value
        end else begin
            if (awvalid && awready) begin aw_got <= 1'b1; awaddr_q <= awaddr; end
            if (wvalid  && wready ) begin
                w_got <= 1'b1; wdata_q <= wdata; wstrb_q <= wstrb;
            end

                if (aw_got && w_got && !bvalid) begin     // both captured: commit
                if (awaddr_q[3:2] == 2'd3) begin
                    bresp <= 2'b10;                   // SLVERR: register is read-only
                end else begin
                    for (i = 0; i < DATA_W/8; i = i + 1)
                        if (wstrb_q[i])
                            regs[awaddr_q[3:2]][8*i +: 8] <= wdata_q[8*i +: 8];
                    bresp <= 2'b00;                   // OKAY
                end
                bvalid <= 1'b1;
                aw_got <= 1'b0;
                w_got  <= 1'b0;
            end else if (bvalid && bready) begin
                bvalid <= 1'b0;
            end
        end
    end

    // ---------------- Read path ----------------
    always @(posedge aclk) begin
        if (!aresetn) begin
            rvalid <= 1'b0; rdata <= {DATA_W{1'b0}}; rresp <= 2'b00;
        end else if (arvalid && arready) begin
            rdata  <= regs[araddr[3:2]];
            rresp  <= 2'b00;
            rvalid <= 1'b1;
        end else if (rvalid && rready) begin
            rvalid <= 1'b0;
        end
    end
endmodule