// maxpool.sv — 2×2 max pooling with stride 2 over 4 feature maps.
//
// Input:  4 × 26 × 26 = 2704 values from featmap_bram (Q16.16, with 1-cycle read latency)
// Output: 4 × 13 × 13 =  676 values written to pool_bram
//
// Loop order: filter(0→3) → pool_row(0→12) → pool_col(0→12) → sub-pixel(0→3)
//
// Input address (featmap_bram, 1-cycle read latency):
//   filter * 676 + (pool_row*2 + sub_r) * 26 + (pool_col*2 + sub_c)
//
// IMPORTANT: featmap_bram has synchronous (registered) reads.
//   - feat_in_addr is registered, so data appears ONE cycle after the address.
//   - The FSM uses a READ_WAIT state to absorb this latency.

import fixedpoint_pkg::*;

module maxpool (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        enable,    // pulse high one cycle to start
    output logic        complete,  // pulses high one cycle when done

    // Read port — featmap_bram (2704 × 32-bit, 1-cycle synchronous read)
    output logic [11:0] feat_in_addr,
    output logic        feat_in_valid,
    input  logic [31:0] feat_in_data,

    // Write port — pool_bram (676 × 32-bit)
    // Address layout: filter * 169 + pool_row * 13 + pool_col
    output logic [9:0]  pool_addr,
    output logic [31:0] pool_data,
    output logic        pool_we
);

    // FSM states
    typedef enum logic [2:0] {
        IDLE      = 3'd0,
        INIT_MAX  = 3'd1,  // reset max_val, issue first read
        READ_WAIT = 3'd2,  // wait one cycle for BRAM read latency
        COMPARE   = 3'd3,  // compare fetched value against max_val
        WRITE_OUT = 3'd4,  // write max to pool_bram
        ADVANCE   = 3'd5,
        DONE      = 3'd6
    } state_t;

    state_t             state_r;
    logic [1:0]         filter_r;    // 0..3
    logic [3:0]         pool_row_r;  // 0..12
    logic [3:0]         pool_col_r;  // 0..12
    logic [1:0]         sub_idx_r;   // 0..3 (encodes sub_r[1]/sub_c[0])
    logic signed [31:0] max_val_r;

    // Running output address register
    logic [9:0] pool_addr_r;

    // Decode sub_idx to (sub_r, sub_c) within the 2×2 window
    logic sub_r, sub_c;
    assign sub_r = sub_idx_r[1];  // sub_r: 0 or 1
    assign sub_c = sub_idx_r[0];  // sub_c: 0 or 1

    // Input address: filter*676 + (pool_row*2 + sub_r)*26 + (pool_col*2 + sub_c)
    // Avoid large multipliers: compute from base offsets using running counters.
    // For simplicity, compute combinationally. Synthesis will optimize.
    logic [11:0] src_row_full, src_col_full;
    assign src_row_full = {pool_row_r, 1'b0} + {11'b0, sub_r};  // pool_row*2 + sub_r
    assign src_col_full = {pool_col_r, 1'b0} + {11'b0, sub_c};  // pool_col*2 + sub_c

    // filter*676 + src_row*26 + src_col
    // We compute this combinationally; synthesis will infer LUTs.
    logic [11:0] filter_base;
    assign filter_base = ({10'b0, filter_r} * 12'd676)
                       + (src_row_full       * 12'd26)
                       + {6'b0, src_col_full[5:0]};

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_r     <= IDLE;
            filter_r    <= '0;
            pool_row_r  <= '0;
            pool_col_r  <= '0;
            sub_idx_r   <= '0;
            max_val_r   <= '0;
            pool_addr_r <= '0;
            complete    <= 1'b0;
            pool_we     <= 1'b0;
            feat_in_valid <= 1'b0;
        end else begin
            complete      <= 1'b0;
            pool_we       <= 1'b0;
            feat_in_valid <= 1'b0;

            case (state_r)
                IDLE: begin
                    if (enable) begin
                        filter_r    <= '0;
                        pool_row_r  <= '0;
                        pool_col_r  <= '0;
                        sub_idx_r   <= '0;
                        pool_addr_r <= '0;
                        state_r     <= INIT_MAX;
                    end
                end

                INIT_MAX: begin
                    // Initialize max_val to minimum signed value, issue first read
                    max_val_r     <= 32'sh80000000;  // most negative Q16.16
                    sub_idx_r     <= '0;
                    // Issue address for sub-pixel (0,0)
                    feat_in_addr  <= filter_base;
                    feat_in_valid <= 1'b1;
                    state_r       <= READ_WAIT;
                end

                READ_WAIT: begin
                    // Absorb 1-cycle BRAM read latency
                    state_r <= COMPARE;
                end

                COMPARE: begin
                    // Update running maximum
                    if ($signed(feat_in_data) > $signed(max_val_r))
                        max_val_r <= signed'(feat_in_data);

                    if (sub_idx_r == 2'd3) begin
                        // All 4 sub-pixels compared — write max
                        state_r <= WRITE_OUT;
                    end else begin
                        // Issue next sub-pixel read
                        sub_idx_r     <= sub_idx_r + 1'b1;
                        feat_in_addr  <= filter_base;
                        feat_in_valid <= 1'b1;
                        state_r       <= READ_WAIT;
                    end
                end

                WRITE_OUT: begin
                    pool_we     <= 1'b1;
                    pool_data   <= max_val_r;
                    pool_addr   <= pool_addr_r;
                    pool_addr_r <= pool_addr_r + 1'b1;
                    state_r     <= ADVANCE;
                end

                ADVANCE: begin
                    // Advance position: col → row → filter
                    if (pool_col_r == 4'd12) begin
                        pool_col_r <= '0;
                        if (pool_row_r == 4'd12) begin
                            pool_row_r <= '0;
                            if (filter_r == 2'd3) begin
                                complete <= 1'b1;
                                state_r  <= DONE;
                            end else begin
                                filter_r  <= filter_r + 1'b1;
                                state_r   <= INIT_MAX;
                            end
                        end else begin
                            pool_row_r <= pool_row_r + 1'b1;
                            state_r    <= INIT_MAX;
                        end
                    end else begin
                        pool_col_r <= pool_col_r + 1'b1;
                        state_r    <= INIT_MAX;
                    end
                end

                DONE: begin
                    state_r <= IDLE;
                end

                default: state_r <= IDLE;
            endcase
        end
    end

endmodule
