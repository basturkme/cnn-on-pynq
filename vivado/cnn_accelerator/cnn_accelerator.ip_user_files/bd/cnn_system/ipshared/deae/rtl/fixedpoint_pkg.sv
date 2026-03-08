// fixedpoint_pkg.sv — Q16.16 fixed-point type definitions and arithmetic.
//
// Q16.16 format:
//   - 32-bit signed integer
//   - Bit 31:    sign
//   - Bits 30:16: integer part (15 bits + sign)
//   - Bits 15:0:  fractional part
//   - Real value = integer_value / 65536
//
// Critical: q16_mul uses full[47:16] of a 64-bit product.
//   32-bit × 32-bit signed = 64-bit Q32.32
//   Bits [47:16] = Q16.16 result (middle 32 bits)

package fixedpoint_pkg;

    // Canonical Q16.16 type
    typedef logic signed [31:0] q16_t;

    // Q16.16 constants
    localparam q16_t Q16_ZERO = 32'sh00000000;  //  0.0
    localparam q16_t Q16_ONE  = 32'sh00010000;  //  1.0
    localparam q16_t Q16_HALF = 32'sh00008000;  //  0.5

    //--------------------------------------------------------------------------
    // q16_mul: multiply two Q16.16 numbers, return Q16.16 result
    //
    //   full = a * b  (64-bit Q32.32 product)
    //   result = full[47:16]
    //
    // IMPORTANT: Do NOT use full[31:0] — that would lose the integer bits.
    //--------------------------------------------------------------------------
    function automatic q16_t q16_mul(input q16_t a, input q16_t b);
        logic signed [63:0] full;
        full = 64'(signed'(a)) * 64'(signed'(b));
        return full[47:16];
    endfunction

    //--------------------------------------------------------------------------
    // q16_relu: ReLU activation — clamp negative values to zero
    //--------------------------------------------------------------------------
    function automatic q16_t q16_relu(input q16_t x);
        return (x[31] == 1'b1) ? Q16_ZERO : x;
    endfunction

endpackage
