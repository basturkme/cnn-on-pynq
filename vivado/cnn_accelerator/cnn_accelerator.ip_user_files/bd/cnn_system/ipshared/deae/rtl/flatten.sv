// flatten.sv — Flatten layer (pass-through).
//
// The maxpool output is already stored linearly in pool_bram as a 676-element
// vector (filter-major order: all 13x13 positions of filter 0, then filter 1, etc.).
// This is exactly the order the FC layer expects for its input.
//
// Therefore, flatten is a zero-cost operation: it simply passes the enable
// signal through and asserts complete one cycle later.
// The fc_layer reads directly from pool_bram without any data movement.

module flatten (
    input  logic clk,
    input  logic rst_n,
    input  logic enable,    // pulse high one cycle to start
    output logic complete   // pulses high one cycle later
);

    // One-cycle delay: complete = enable delayed by one clock
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            complete <= 1'b0;
        else
            complete <= enable;
    end

endmodule
