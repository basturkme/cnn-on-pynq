// conv_layer.sv — 4-filter 3×3 convolution on 28×28 input, followed by ReLU.
//
// Output: 4 × 26 × 26 = 2704 feature map values in Q16.16.
//
// Loop order: filter(0→3) → out_row(0→25) → out_col(0→25) → kernel(3×3 = 9 MACs)
// Total MAC cycles: 4 × 26 × 26 × 9 = 24,336 (plus bias-load and write cycles)
//
// Pixel address calculation: (out_row + kr) * 28 + (out_col + kc)
// A 30-entry row-start ROM avoids an explicit multiplier on the critical path.
// row_start[i] = i * 28  for i = 0..29
//
// BRAM interfaces:
//   image_bram: async read (combinational). pixel_addr → pixel_data same cycle.
//   featmap_bram: synchronous write. feat_we/feat_addr/feat_data → written next cycle.

`include "weights/conv_weights.svh"

import fixedpoint_pkg::*;

module conv_layer (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        enable,    // pulse high one cycle to start
    output logic        complete,  // pulses high one cycle when done

    // Read port — image BRAM (784 × 32-bit, asynchronous read)
    output logic [9:0]  pixel_addr,   // 0..783
    output logic        pixel_valid,  // address is valid
    input  logic [31:0] pixel_data,   // Q16.16 pixel value

    // Write port — feature map BRAM (2704 × 32-bit)
    // Address layout: filter * 676 + out_row * 26 + out_col
    output logic [11:0] feat_addr,    // 0..2703
    output logic [31:0] feat_data,    // Q16.16 output (after ReLU)
    output logic        feat_we       // write enable
);

    // FSM states
    typedef enum logic [2:0] {
        IDLE        = 3'd0,
        LOAD_BIAS   = 3'd1,  // acc = CONV_BIAS[filter], reset kr/kc
        MAC         = 3'd2,  // acc += pixel * weight
        WRITE_OUT   = 3'd3,  // apply ReLU, write to featmap BRAM
        ADVANCE     = 3'd4,  // increment loop counters
        DONE        = 3'd5
    } state_t;

    state_t             state_r;
    logic [1:0]         filter_r;    // current filter  0..3
    logic [4:0]         out_row_r;   // output row      0..25
    logic [4:0]         out_col_r;   // output column   0..25
    logic [1:0]         kr_r;        // kernel row      0..2
    logic [1:0]         kc_r;        // kernel column   0..2
    logic signed [31:0] acc_r;       // Q16.16 accumulator

    // Row-start ROM: row_start[i] = i * 28 for i = 0..29
    // Avoids a multiplier in the pixel address path.
    logic [9:0] row_start [0:29];
    generate
        genvar gi;
        for (gi = 0; gi < 30; gi++) begin : gen_row_start
            assign row_start[gi] = gi * 28;
        end
    endgenerate

    // Pixel address: (out_row + kr) * 28 + (out_col + kc)
    logic [4:0] src_row, src_col;
    assign src_row   = out_row_r + {3'b0, kr_r};
    assign src_col   = out_col_r + {3'b0, kc_r};
    assign pixel_addr = row_start[src_row] + {5'b0, src_col};

    // Feature map write address: filter * 676 + out_row * 26 + out_col
    // Computed combinationally using stored counters (no multiply needed at runtime
    // since we advance one position at a time — use a running address register).
    logic [11:0] feat_addr_r;  // running output address

    // Weight lookup (combinational from localparam in conv_weights.svh)
    wire signed [31:0] current_weight = CONV_WEIGHTS[filter_r][kr_r][kc_r];
    wire signed [31:0] current_bias   = CONV_BIAS[filter_r];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_r     <= IDLE;
            filter_r    <= '0;
            out_row_r   <= '0;
            out_col_r   <= '0;
            kr_r        <= '0;
            kc_r        <= '0;
            acc_r       <= '0;
            feat_addr_r <= '0;
            complete    <= 1'b0;
            feat_we     <= 1'b0;
        end else begin
            complete <= 1'b0;
            feat_we  <= 1'b0;

            case (state_r)
                IDLE: begin
                    if (enable) begin
                        filter_r    <= '0;
                        out_row_r   <= '0;
                        out_col_r   <= '0;
                        kr_r        <= '0;
                        kc_r        <= '0;
                        feat_addr_r <= '0;
                        state_r     <= LOAD_BIAS;
                    end
                end

                LOAD_BIAS: begin
                    // Load bias for current (filter, out_row, out_col)
                    acc_r  <= current_bias;
                    kr_r   <= '0;
                    kc_r   <= '0;
                    state_r <= MAC;
                end

                MAC: begin
                    // acc += weight[filter][kr][kc] * pixel[src_row][src_col]
                    acc_r <= acc_r + q16_mul(current_weight, signed'(pixel_data));

                    // Advance kernel position
                    if (kc_r == 2'd2) begin
                        kc_r <= '0;
                        if (kr_r == 2'd2) begin
                            // All 9 kernel elements done
                            kr_r    <= '0;
                            state_r <= WRITE_OUT;
                        end else begin
                            kr_r <= kr_r + 1'b1;
                        end
                    end else begin
                        kc_r <= kc_r + 1'b1;
                    end
                end

                WRITE_OUT: begin
                    // Apply ReLU and write to feature map BRAM
                    feat_we   <= 1'b1;
                    feat_data <= q16_relu(acc_r);
                    feat_addr <= feat_addr_r;
                    feat_addr_r <= feat_addr_r + 1'b1;
                    state_r   <= ADVANCE;
                end

                ADVANCE: begin
                    // Advance output position: col → row → filter
                    if (out_col_r == 5'd25) begin
                        out_col_r <= '0;
                        if (out_row_r == 5'd25) begin
                            out_row_r <= '0;
                            if (filter_r == 2'd3) begin
                                // All filters done
                                complete <= 1'b1;
                                state_r  <= DONE;
                            end else begin
                                filter_r <= filter_r + 1'b1;
                                state_r  <= LOAD_BIAS;
                            end
                        end else begin
                            out_row_r <= out_row_r + 1'b1;
                            state_r   <= LOAD_BIAS;
                        end
                    end else begin
                        out_col_r <= out_col_r + 1'b1;
                        state_r   <= LOAD_BIAS;
                    end
                end

                DONE: begin
                    state_r <= IDLE;
                end

                default: state_r <= IDLE;
            endcase
        end
    end

    assign pixel_valid = (state_r == MAC);

endmodule
