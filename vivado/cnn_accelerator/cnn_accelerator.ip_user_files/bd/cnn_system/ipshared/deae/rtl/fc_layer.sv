// fc_layer.sv — Fully-connected layer: 10 neurons run sequentially.
//
// Instantiates one neuron module and drives it 10 times (neuron_idx 0..9).
// After each neuron completes, the result is stored in output_regs[].
// When all 10 neurons are done, asserts complete for one cycle.

import fixedpoint_pkg::*;

module fc_layer (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        enable,    // pulse high one cycle to start
    output logic        complete,  // pulses high one cycle when all 10 done

    // Shared read port to pool_bram (676-element flattened vector)
    output logic [9:0]  vec_addr,
    output logic        vec_valid,
    input  logic [31:0] vec_data,

    // Output register read port (read by axi_wrapper via cnn_top)
    input  logic [3:0]  out_rd_addr,
    output logic [31:0] out_rd_data
);

    // FSM states
    typedef enum logic [1:0] {
        IDLE       = 2'd0,
        RUN_NEURON = 2'd1,  // a neuron is running
        COLLECT    = 2'd2,  // collect result, decide next
        DONE       = 2'd3
    } state_t;

    state_t        state_r;
    logic [3:0]    neuron_idx_r;  // current neuron 0..9

    // Output register bank: 10 × 32-bit Q16.16 scores
    logic [31:0] output_regs [0:9];

    // Neuron control signals
    logic        neuron_enable;
    logic        neuron_complete;
    logic [31:0] neuron_result;
    logic        neuron_result_valid;

    // Instantiate single reusable neuron
    neuron #(.N_INPUTS(676)) u_neuron (
        .clk          (clk),
        .rst_n        (rst_n),
        .enable       (neuron_enable),
        .complete     (neuron_complete),
        .neuron_idx   (neuron_idx_r),
        .vec_addr     (vec_addr),
        .vec_valid    (vec_valid),
        .vec_data     (vec_data),
        .result       (neuron_result),
        .result_valid (neuron_result_valid)
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_r       <= IDLE;
            neuron_idx_r  <= '0;
            neuron_enable <= 1'b0;
            complete      <= 1'b0;
        end else begin
            neuron_enable <= 1'b0;  // default: no enable pulse
            complete      <= 1'b0;

            case (state_r)
                IDLE: begin
                    if (enable) begin
                        neuron_idx_r  <= '0;
                        neuron_enable <= 1'b1;  // start neuron 0
                        state_r       <= RUN_NEURON;
                    end
                end

                RUN_NEURON: begin
                    // Wait for neuron to finish
                    if (neuron_complete) begin
                        state_r <= COLLECT;
                    end
                end

                COLLECT: begin
                    // Store the result (result is stable when neuron_complete was asserted)
                    output_regs[neuron_idx_r] <= neuron_result;

                    if (neuron_idx_r == 4'd9) begin
                        // All 10 neurons done
                        complete <= 1'b1;
                        state_r  <= DONE;
                    end else begin
                        // Start next neuron
                        neuron_idx_r  <= neuron_idx_r + 1'b1;
                        neuron_enable <= 1'b1;
                        state_r       <= RUN_NEURON;
                    end
                end

                DONE: begin
                    state_r <= IDLE;
                end

                default: state_r <= IDLE;
            endcase
        end
    end

    // Output register read port (combinational)
    assign out_rd_data = output_regs[out_rd_addr];

endmodule
