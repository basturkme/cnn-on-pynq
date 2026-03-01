// neuron.sv — Single fully-connected neuron with sequential MAC and ReLU.
//
// Computes: result = ReLU( bias + sum(weight[i] * input[i], i=0..N-1) )
// All arithmetic is Q16.16 fixed-point.
//
// Operation:
//   1. On enable, load accumulator with FC_BIAS[neuron_idx].
//   2. Each clock cycle: acc += FC_WEIGHTS[neuron_idx][input_idx] * vec_data
//      (the wrapper must hold vec_data stable after vec_addr changes —
//       combinational read from an async BRAM or registered with 1-cycle delay
//       handled by the caller)
//   3. After 676 MACs, apply ReLU and assert complete.
//
// BRAM timing: This module issues vec_addr and expects vec_data on the SAME clock
// cycle (combinational / asynchronous read from pool_bram in cnn_top).
// If pool_bram has 1-cycle read latency, the parent must add a pipeline stage.

`include "weights/fc_weights.svh"

import fixedpoint_pkg::*;

module neuron #(
    parameter int N_INPUTS = 676   // number of inputs (flattened feature map size)
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        enable,      // pulse high for one cycle to start
    output logic        complete,    // pulses high for one cycle when done

    input  logic [3:0]  neuron_idx,  // which neuron (0..9), selects weights/bias

    // Read port to the flattened vector BRAM (pool_bram in cnn_top)
    output logic [9:0]  vec_addr,    // input index 0..675
    output logic        vec_valid,   // vec_addr is valid this cycle
    input  logic [31:0] vec_data,    // Q16.16 input value from BRAM

    // Output
    output logic [31:0] result,      // Q16.16 score after ReLU
    output logic        result_valid // result is stable (same cycle as complete)
);

    // FSM states
    typedef enum logic [1:0] {
        IDLE     = 2'd0,
        MAC      = 2'd1,  // accumulate: acc += weight * input (676 cycles)
        RELU_OUT = 2'd2,  // apply ReLU, assert complete
        DONE     = 2'd3
    } state_t;

    state_t              state_r;
    logic [9:0]          input_idx_r;  // current input index 0..675
    logic signed [31:0]  acc_r;        // Q16.16 accumulator

    // Weight lookup (combinational ROM from localparam in fc_weights.svh)
    wire signed [31:0] current_weight = FC_WEIGHTS[neuron_idx][input_idx_r];
    wire signed [31:0] current_bias   = FC_BIAS[neuron_idx];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_r     <= IDLE;
            input_idx_r <= '0;
            acc_r       <= '0;
            complete    <= 1'b0;
            result      <= '0;
            result_valid<= 1'b0;
        end else begin
            complete     <= 1'b0;  // default: not complete
            result_valid <= 1'b0;

            case (state_r)
                IDLE: begin
                    if (enable) begin
                        // Load bias into accumulator, start at input index 0
                        acc_r       <= current_bias;
                        input_idx_r <= '0;
                        state_r     <= MAC;
                    end
                end

                MAC: begin
                    // Accumulate: acc += weight[neuron_idx][input_idx] * vec_data
                    acc_r <= acc_r + q16_mul(current_weight, signed'(vec_data));

                    if (input_idx_r == N_INPUTS - 1) begin
                        // Last MAC done — move to ReLU
                        state_r <= RELU_OUT;
                    end else begin
                        input_idx_r <= input_idx_r + 1'b1;
                    end
                end

                RELU_OUT: begin
                    result       <= q16_relu(acc_r);
                    result_valid <= 1'b1;
                    complete     <= 1'b1;
                    state_r      <= DONE;
                end

                DONE: begin
                    state_r <= IDLE;
                end

                default: state_r <= IDLE;
            endcase
        end
    end

    // Drive BRAM address — valid during MAC state
    assign vec_valid = (state_r == MAC);
    assign vec_addr  = input_idx_r;

endmodule
