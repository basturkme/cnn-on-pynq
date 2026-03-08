// cnn_top.sv — Top-level CNN accelerator.
//
// Connects all pipeline stages and manages internal BRAMs:
//
//   image_bram   [784 × 32-bit]  — written by AXI wrapper, async read by conv_layer
//   featmap_bram [2704 × 32-bit] — written by conv_layer, sync read by maxpool
//   pool_bram    [676 × 32-bit]  — written by maxpool, sync read by fc_layer
//   output_regs  [10 × 32-bit]   — written by fc_layer, read by AXI wrapper
//
// Control FSM:
//   IDLE → RUN_CONV → WAIT_CONV → RUN_POOL → WAIT_POOL →
//   RUN_FLATTEN → WAIT_FLATTEN → RUN_FC → WAIT_FC → OUTPUT_READY → IDLE
//
// Interface to AXI wrapper:
//   start         — one-cycle pulse to begin inference
//   done          — asserted when results are ready (cleared on next start)
//   busy          — asserted while inference is in progress
//   img_wr_*      — write port for loading the 28×28 input image
//   out_rd_*      — read port for reading the 10 output scores

import fixedpoint_pkg::*;

module cnn_top (
    input  logic        clk,
    input  logic        rst_n,

    // Control interface (from AXI wrapper)
    input  logic        start,     // one-cycle pulse
    output logic        done,      // held high until next start
    output logic        busy,

    // Image BRAM write port (from AXI wrapper — written before start)
    input  logic [9:0]  img_wr_addr,   // pixel index 0..783
    input  logic [31:0] img_wr_data,   // Q16.16 pixel value
    input  logic        img_wr_en,

    // Output register read port (to AXI wrapper)
    input  logic [3:0]  out_rd_addr,   // neuron index 0..9
    output logic [31:0] out_rd_data
);

    // =========================================================================
    // Internal BRAM declarations
    // =========================================================================

    // image_bram: 784 × 32-bit, asynchronous read (distributed RAM)
    // Written by AXI, read by conv_layer
    logic [31:0] image_bram [0:783];

    // featmap_bram: 2704 × 32-bit, synchronous read (block RAM)
    // Written by conv_layer, read by maxpool (1-cycle latency)
    logic [31:0] featmap_bram [0:2703];

    // pool_bram: 676 × 32-bit, asynchronous read for fc_layer
    // (676 × 32 = 21Kbits — synthesis may use BRAM or distributed RAM)
    logic [31:0] pool_bram [0:675];

    // =========================================================================
    // Image BRAM — write port (from AXI)
    // =========================================================================

    always_ff @(posedge clk) begin
        if (img_wr_en)
            image_bram[img_wr_addr] <= img_wr_data;
    end

    // =========================================================================
    // Conv layer wires
    // =========================================================================

    logic [9:0]  conv_pixel_addr;
    logic        conv_pixel_valid;
    logic [31:0] conv_pixel_data;
    logic [11:0] conv_feat_addr;
    logic [31:0] conv_feat_data;
    logic        conv_feat_we;
    logic        conv_enable;
    logic        conv_complete;

    // Asynchronous pixel read
    assign conv_pixel_data = image_bram[conv_pixel_addr];

    // Feature map BRAM write port (from conv_layer)
    always_ff @(posedge clk) begin
        if (conv_feat_we)
            featmap_bram[conv_feat_addr] <= conv_feat_data;
    end

    // =========================================================================
    // MaxPool layer wires
    // =========================================================================

    logic [11:0] pool_feat_addr;
    logic        pool_feat_valid;
    logic [31:0] pool_feat_data;
    logic [9:0]  pool_out_addr;
    logic [31:0] pool_out_data;
    logic        pool_out_we;
    logic        pool_enable;
    logic        pool_complete;

    // Featmap BRAM read port — synchronous (1-cycle latency)
    always_ff @(posedge clk) begin
        if (pool_feat_valid)
            pool_feat_data <= featmap_bram[pool_feat_addr];
    end

    // Pool BRAM write port (from maxpool)
    always_ff @(posedge clk) begin
        if (pool_out_we)
            pool_bram[pool_out_addr] <= pool_out_data;
    end

    // =========================================================================
    // Flatten layer wires
    // =========================================================================

    logic flatten_enable;
    logic flatten_complete;

    // =========================================================================
    // FC layer wires
    // =========================================================================

    logic [9:0]  fc_vec_addr;
    logic        fc_vec_valid;
    logic [31:0] fc_vec_data;
    logic        fc_enable;
    logic        fc_complete;

    // Pool BRAM read port for FC layer — asynchronous read
    // pool_bram is small enough for distributed RAM (21 Kbits)
    assign fc_vec_data = pool_bram[fc_vec_addr];

    // =========================================================================
    // Module instantiations
    // =========================================================================

    conv_layer u_conv (
        .clk         (clk),
        .rst_n       (rst_n),
        .enable      (conv_enable),
        .complete    (conv_complete),
        .pixel_addr  (conv_pixel_addr),
        .pixel_valid (conv_pixel_valid),
        .pixel_data  (conv_pixel_data),
        .feat_addr   (conv_feat_addr),
        .feat_data   (conv_feat_data),
        .feat_we     (conv_feat_we)
    );

    maxpool u_maxpool (
        .clk          (clk),
        .rst_n        (rst_n),
        .enable       (pool_enable),
        .complete     (pool_complete),
        .feat_in_addr (pool_feat_addr),
        .feat_in_valid(pool_feat_valid),
        .feat_in_data (pool_feat_data),
        .pool_addr    (pool_out_addr),
        .pool_data    (pool_out_data),
        .pool_we      (pool_out_we)
    );

    flatten u_flatten (
        .clk      (clk),
        .rst_n    (rst_n),
        .enable   (flatten_enable),
        .complete (flatten_complete)
    );

    fc_layer u_fc (
        .clk        (clk),
        .rst_n      (rst_n),
        .enable     (fc_enable),
        .complete   (fc_complete),
        .vec_addr   (fc_vec_addr),
        .vec_valid  (fc_vec_valid),
        .vec_data   (fc_vec_data),
        .out_rd_addr(out_rd_addr),
        .out_rd_data(out_rd_data)
    );

    // =========================================================================
    // Top-level control FSM
    // =========================================================================

    typedef enum logic [3:0] {
        TOP_IDLE         = 4'd0,
        TOP_RUN_CONV     = 4'd1,
        TOP_WAIT_CONV    = 4'd2,
        TOP_RUN_POOL     = 4'd3,
        TOP_WAIT_POOL    = 4'd4,
        TOP_RUN_FLATTEN  = 4'd5,
        TOP_WAIT_FLATTEN = 4'd6,
        TOP_RUN_FC       = 4'd7,
        TOP_WAIT_FC      = 4'd8,
        TOP_OUTPUT_READY = 4'd9
    } top_state_t;

    top_state_t top_state_r;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            top_state_r    <= TOP_IDLE;
            done           <= 1'b0;
            busy           <= 1'b0;
            conv_enable    <= 1'b0;
            pool_enable    <= 1'b0;
            flatten_enable <= 1'b0;
            fc_enable      <= 1'b0;
        end else begin
            // Default: no enable pulses
            conv_enable    <= 1'b0;
            pool_enable    <= 1'b0;
            flatten_enable <= 1'b0;
            fc_enable      <= 1'b0;

            case (top_state_r)
                TOP_IDLE: begin
                    if (start) begin
                        done         <= 1'b0;
                        busy         <= 1'b1;
                        conv_enable  <= 1'b1;
                        top_state_r  <= TOP_WAIT_CONV;
                    end
                end

                TOP_RUN_CONV: begin
                    conv_enable <= 1'b1;
                    top_state_r <= TOP_WAIT_CONV;
                end

                TOP_WAIT_CONV: begin
                    if (conv_complete) begin
                        pool_enable <= 1'b1;
                        top_state_r <= TOP_WAIT_POOL;
                    end
                end

                TOP_RUN_POOL: begin
                    pool_enable <= 1'b1;
                    top_state_r <= TOP_WAIT_POOL;
                end

                TOP_WAIT_POOL: begin
                    if (pool_complete) begin
                        flatten_enable <= 1'b1;
                        top_state_r    <= TOP_WAIT_FLATTEN;
                    end
                end

                TOP_RUN_FLATTEN: begin
                    flatten_enable <= 1'b1;
                    top_state_r    <= TOP_WAIT_FLATTEN;
                end

                TOP_WAIT_FLATTEN: begin
                    if (flatten_complete) begin
                        fc_enable   <= 1'b1;
                        top_state_r <= TOP_WAIT_FC;
                    end
                end

                TOP_RUN_FC: begin
                    fc_enable   <= 1'b1;
                    top_state_r <= TOP_WAIT_FC;
                end

                TOP_WAIT_FC: begin
                    if (fc_complete) begin
                        done        <= 1'b1;
                        busy        <= 1'b0;
                        top_state_r <= TOP_OUTPUT_READY;
                    end
                end

                TOP_OUTPUT_READY: begin
                    // Remain here until next start pulse
                    if (start) begin
                        done        <= 1'b0;
                        busy        <= 1'b1;
                        conv_enable <= 1'b1;
                        top_state_r <= TOP_WAIT_CONV;
                    end
                end

                default: top_state_r <= TOP_IDLE;
            endcase
        end
    end

endmodule
