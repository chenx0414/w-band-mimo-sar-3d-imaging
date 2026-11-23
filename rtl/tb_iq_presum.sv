module tb_iq_presum;
    logic clk=0, rst=1, in_valid=0, last=0, out_ready=0;
    logic signed [13:0] in_i,in_q;
    wire in_ready,short_valid,wide_valid;
    wire [5:0] short_count;
    wire signed [19:0] short_i,short_q;
    wire signed [22:0] wide_i,wide_q;
    iq_presum dut(.*);
    always #5 clk=~clk;

    int ai[0:1023], aq[0:1023];
    int n=0, tick=0, short_seen=0, wide_seen=0, segments=0;
    int expected_si,expected_sq,expected_wi,expected_wq,expected_count;
    bit pending_s=0,pending_w=0;
    // Independent reference uses direct sums of accepted inputs; gaps and stalls
    // must not move a window or change a pending payload.
    always @(posedge clk) if (!rst) begin
        if (short_valid !== pending_s || wide_valid !== pending_w) $fatal(1,"valid mismatch");
        if (short_valid && (short_i !== expected_si || short_q !== expected_sq ||
                            short_count !== expected_count)) $fatal(1,"short sum mismatch");
        if (wide_valid && (wide_i !== expected_wi || wide_q !== expected_wq))
            $fatal(1,"wide sum mismatch");
        if (out_ready) begin
            short_seen += pending_s; wide_seen += pending_w;
            pending_s=0; pending_w=0;
        end
        if (in_valid && in_ready) begin
            ai[n]=in_i; aq[n]=in_q; n++;
            pending_s= n%33==0 || last;
            pending_w= n>=265 && (n-265)%66==0;
            if (pending_s) begin
                expected_count=(n-1)%33+1; expected_si=0; expected_sq=0;
                for (int k=n-expected_count;k<n;k++) begin
                    expected_si+=ai[k]; expected_sq+=aq[k];
                end
            end
            if (pending_w) begin
                expected_wi=0; expected_wq=0;
                for (int k=n-265;k<n;k++) begin expected_wi+=ai[k]; expected_wq+=aq[k]; end
            end
            if (last) begin n=0; segments++; end
        end
    end
    task automatic send_segment(input int length,input int pattern);
        for (int j=0;j<length;j++) begin
            @(negedge clk); in_valid=0; out_ready=1;
            if (j%17==3) @(negedge clk);
            in_valid=1; last=j==length-1;
            case (pattern)
                0: begin in_i=-8192; in_q=8191; end
                1: begin in_i=8191; in_q=-8192; end
                default: begin in_i=j*547+851; in_q=j*j-1234; end
            endcase
            do begin
                out_ready=(tick%11>=3); tick++;
                @(posedge clk);
                if (!in_ready) @(negedge clk);
            end while (!in_ready);
        end
    endtask
    initial begin
        repeat (3) @(negedge clk); rst=0;
        send_segment(793,0); send_segment(990,1); send_segment(1,2); send_segment(819,2);
        @(negedge clk); in_valid=0; out_ready=1;
        repeat (2) @(negedge clk);
        if (segments!=4 || short_seen!=81 || wide_seen!=29) $fatal(1,"packet counts %d %d",short_seen,wide_seen);
        $display("PASS iq_presum: %0d segments, %0d short and %0d wide sums",segments,short_seen,wide_seen);
        $finish;
    end
endmodule
