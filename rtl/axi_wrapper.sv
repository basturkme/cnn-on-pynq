// axi_wrapper.sv — AXI4-Lite slave wrapper for the CNN accelerator.
//
// Register map (byte addresses):
//   0x0000         Control register (write-only)
//                    bit 0: start — rising-edge detected to trigger inference
//                    bit 1: reset — synchronous reset of CNN core
//   0x0004         Status register (read-only)
//                    bit 0: done  — inference complete (cleared on next start)
//                    bit 1: busy  — inference in progress
//   0x0008–0x0C47  Image BRAM (784 pixels × 4 bytes = 3136 bytes)
//                    Write pixels here before asserting start.
//                    BRAM index = (addr - 0x0008) >> 2
//   0x0C48–0x0C6B  Output registers (10 neurons × 4 bytes = 40 bytes)
//                    Read the 10 Q16.16 output scores after done=1.
//                    Neuron index = (addr - 0x0C48) >> 2
//
// AXI-Lite protocol notes:
//   - Write address and write data channels are latched independently.
//   - The write is executed only when BOTH channels have been received.
//   - Read response is provided combinationally (zero wait states).
//   - BRESP and RRESP are always OKAY (2'b00).

import fixedpoint_pkg::*;

module axi_wrapper (
    // AXI clock and reset (active-low)
    input  logic        s_axi_aclk,
    input  logic        s_axi_aresetn,

    // Write address channel
    input  logic [15:0] s_axi_awaddr,
    input  logic        s_axi_awvalid,
    output logic        s_axi_awready,

    // Write data channel
    input  logic [31:0] s_axi_wdata,
    input  logic [3:0]  s_axi_wstrb,   // byte enables (not decoded — full word writes assumed)
    input  logic        s_axi_wvalid,
    output logic        s_axi_wready,

    // Write response channel
    output logic [1:0]  s_axi_bresp,
    output logic        s_axi_bvalid,
    input  logic        s_axi_bready,

    // Read address channel
    input  logic [15:0] s_axi_araddr,
    input  logic        s_axi_arvalid,
    output logic        s_axi_arready,

    // Read data channel
    output logic [31:0] s_axi_rdata,
    output logic [1:0]  s_axi_rresp,
    output logic        s_axi_rvalid,
    input  logic        s_axi_rready
);

    // =========================================================================
    // CNN top instance
    // =========================================================================

    logic        cnn_start;
    logic        cnn_done;
    logic        cnn_busy;
    logic [9:0]  img_wr_addr;
    logic [31:0] img_wr_data;
    logic        img_wr_en;
    logic [3:0]  out_rd_addr;
    logic [31:0] out_rd_data;

    // Synchronous reset derived from AXI reset or control register reset bit
    logic cnn_rst_n;

    cnn_top u_cnn_top (
        .clk         (s_axi_aclk),
        .rst_n       (cnn_rst_n),
        .start       (cnn_start),
        .done        (cnn_done),
        .busy        (cnn_busy),
        .img_wr_addr (img_wr_addr),
        .img_wr_data (img_wr_data),
        .img_wr_en   (img_wr_en),
        .out_rd_addr (out_rd_addr),
        .out_rd_data (out_rd_data)
    );

    // =========================================================================
    // Address decode helpers
    // =========================================================================

    localparam logic [15:0] CTRL_ADDR    = 16'h0000;
    localparam logic [15:0] STATUS_ADDR  = 16'h0004;
    localparam logic [15:0] IMAGE_BASE   = 16'h0008;
    localparam logic [15:0] IMAGE_TOP    = 16'h0C47;  // 0x0008 + 784*4 - 1
    localparam logic [15:0] OUTPUT_BASE  = 16'h0C48;
    localparam logic [15:0] OUTPUT_TOP   = 16'h0C6B;  // 0x0C48 + 10*4 - 1

    // =========================================================================
    // Write FSM
    // =========================================================================

    typedef enum logic [1:0] {
        WR_IDLE = 2'd0,
        WR_EXEC = 2'd1,  // both awvalid and wvalid received, execute write
        WR_RESP = 2'd2   // assert bvalid, wait for bready
    } wr_state_t;

    wr_state_t  wr_state_r;
    logic [15:0] wr_addr_r;
    logic [31:0] wr_data_r;
    logic        aw_done_r;  // write address has been latched
    logic        w_done_r;   // write data has been latched

    // Start signal generation: edge detect on control register bit 0
    logic        ctrl_start_r;
    logic        ctrl_start_prev;
    logic        ctrl_reset_r;

    assign cnn_start = ctrl_start_r & ~ctrl_start_prev;
    assign cnn_rst_n = s_axi_aresetn & ~ctrl_reset_r;

    always_ff @(posedge s_axi_aclk or negedge s_axi_aresetn) begin
        if (!s_axi_aresetn) begin
            wr_state_r    <= WR_IDLE;
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;
            s_axi_bvalid  <= 1'b0;
            s_axi_bresp   <= 2'b00;
            wr_addr_r     <= '0;
            wr_data_r     <= '0;
            aw_done_r     <= 1'b0;
            w_done_r      <= 1'b0;
            img_wr_en     <= 1'b0;
            img_wr_addr   <= '0;
            img_wr_data   <= '0;
            ctrl_start_r  <= 1'b0;
            ctrl_start_prev <= 1'b0;
            ctrl_reset_r  <= 1'b0;
        end else begin
            // Maintain edge-detect register
            ctrl_start_prev <= ctrl_start_r;

            // Default: clear single-cycle signals
            img_wr_en  <= 1'b0;
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;

            case (wr_state_r)
                WR_IDLE: begin
                    // Accept write address
                    if (s_axi_awvalid && !aw_done_r) begin
                        wr_addr_r     <= s_axi_awaddr;
                        aw_done_r     <= 1'b1;
                        s_axi_awready <= 1'b1;
                    end
                    // Accept write data
                    if (s_axi_wvalid && !w_done_r) begin
                        wr_data_r    <= s_axi_wdata;
                        w_done_r     <= 1'b1;
                        s_axi_wready <= 1'b1;
                    end
                    // Execute when both received
                    if ((aw_done_r || (s_axi_awvalid)) &&
                        (w_done_r  || (s_axi_wvalid))) begin
                        wr_state_r <= WR_EXEC;
                    end
                end

                WR_EXEC: begin
                    // Decode and execute write
                    if (wr_addr_r == CTRL_ADDR) begin
                        ctrl_start_r <= wr_data_r[0];
                        ctrl_reset_r <= wr_data_r[1];
                    end else if (wr_addr_r >= IMAGE_BASE && wr_addr_r <= IMAGE_TOP) begin
                        img_wr_addr <= (wr_addr_r - IMAGE_BASE) >> 2;
                        img_wr_data <= wr_data_r;
                        img_wr_en   <= 1'b1;
                    end
                    // Note: output registers are read-only — writes are ignored.

                    // Reset latches and issue response
                    aw_done_r  <= 1'b0;
                    w_done_r   <= 1'b0;
                    s_axi_bvalid <= 1'b1;
                    s_axi_bresp  <= 2'b00;  // OKAY
                    wr_state_r <= WR_RESP;
                end

                WR_RESP: begin
                    if (s_axi_bready) begin
                        s_axi_bvalid <= 1'b0;
                        wr_state_r   <= WR_IDLE;
                    end
                end

                default: wr_state_r <= WR_IDLE;
            endcase
        end
    end

    // =========================================================================
    // Read FSM
    // =========================================================================

    typedef enum logic [0:0] {
        RD_IDLE = 1'b0,
        RD_DATA = 1'b1   // assert rvalid with read data
    } rd_state_t;

    rd_state_t   rd_state_r;
    logic [15:0] rd_addr_r;

    // Output address to cnn_top (combinational — latched address used for read)
    assign out_rd_addr = (rd_addr_r - OUTPUT_BASE) >> 2;

    always_ff @(posedge s_axi_aclk or negedge s_axi_aresetn) begin
        if (!s_axi_aresetn) begin
            rd_state_r    <= RD_IDLE;
            s_axi_arready <= 1'b0;
            s_axi_rvalid  <= 1'b0;
            s_axi_rdata   <= '0;
            s_axi_rresp   <= 2'b00;
            rd_addr_r     <= '0;
        end else begin
            s_axi_arready <= 1'b0;

            case (rd_state_r)
                RD_IDLE: begin
                    if (s_axi_arvalid) begin
                        rd_addr_r     <= s_axi_araddr;
                        s_axi_arready <= 1'b1;
                        rd_state_r    <= RD_DATA;
                    end
                end

                RD_DATA: begin
                    s_axi_rvalid <= 1'b1;
                    s_axi_rresp  <= 2'b00;  // OKAY

                    // Read data mux
                    if (rd_addr_r == STATUS_ADDR) begin
                        s_axi_rdata <= {30'b0, cnn_busy, cnn_done};
                    end else if (rd_addr_r >= OUTPUT_BASE && rd_addr_r <= OUTPUT_TOP) begin
                        s_axi_rdata <= out_rd_data;
                    end else begin
                        s_axi_rdata <= 32'hDEADBEEF;  // undefined register
                    end

                    if (s_axi_rready) begin
                        s_axi_rvalid <= 1'b0;
                        rd_state_r   <= RD_IDLE;
                    end
                end

                default: rd_state_r <= RD_IDLE;
            endcase
        end
    end

endmodule
