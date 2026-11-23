// One frequency and Tx/Rx pair. One accepted I/Q input per platform position.
// The consumer accepts both valid outputs together. last closes the segment.
module iq_presum (
    input  logic clk, rst, in_valid, last, out_ready,
    input  logic signed [13:0] in_i, in_q,
    output logic in_ready, short_valid, wide_valid,
    output logic [5:0] short_count,
    output logic signed [19:0] short_i, short_q,
    output logic signed [22:0] wide_i, wide_q
);
    logic [5:0] pos;
    logic [2:0] slot;
    logic full;
    wire emit_short = pos == 32 || last;
    wire emit_wide = full && !slot[0] && pos == 0;
    assign in_ready = !(short_valid || wide_valid) || out_ready;

    always_ff @(posedge clk) begin
        if (rst) begin
            pos <= 0;
            slot <= 0;
            full <= 0;
            short_valid <= 0;
            wide_valid <= 0;
            short_count <= 0;
        end else if (in_ready) begin
            short_valid <= in_valid && emit_short;
            wide_valid <= in_valid && emit_wide;
            if (in_valid) begin
                if (emit_short) short_count <= pos + 1'b1;
                if (last) begin
                    pos <= 0;
                    slot <= 0;
                    full <= 0;
                end else if (emit_short) begin
                    pos <= 0;
                    slot <= slot + 1'b1;
                    if (slot == 7) full <= 1;
                end else pos <= pos + 1'b1;
            end
        end
    end

    for (genvar part = 0; part < 2; part++) begin : component
        wire signed [13:0] sample = part == 0 ? in_i : in_q;
        logic signed [19:0] block_sum, history [0:7], short_word;
        logic signed [22:0] rolling_sum, wide_word;
        wire signed [19:0] extended = {{6{sample[13]}},sample};
        wire signed [19:0] next_block = block_sum + extended;
        wire signed [19:0] oldest = full ? history[slot] : 20'sd0;
        always_ff @(posedge clk) begin
            if (rst) begin
                block_sum <= 0;
                rolling_sum <= 0;
            end else if (in_ready && in_valid) begin
                if (emit_short) short_word <= next_block;
                if (emit_wide) wide_word <= rolling_sum + $signed(sample);
                if (last) begin
                    block_sum <= 0;
                    rolling_sum <= 0;
                end else if (emit_short) begin
                    history[slot] <= next_block;
                    rolling_sum <= rolling_sum - $signed(oldest) + $signed(next_block);
                    block_sum <= 0;
                end else block_sum <= next_block;
            end
        end
        if (part == 0) begin
            assign short_i = short_word;
            assign wide_i = wide_word;
        end else begin
            assign short_q = short_word;
            assign wide_q = wide_word;
        end
    end
endmodule
