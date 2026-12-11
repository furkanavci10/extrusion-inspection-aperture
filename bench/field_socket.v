module field_socket(
    input clk,lane_clk,reset,
    input [39:0] raw_sample,input sample_valid,
    input [23:0] reference_notice,input reference_valid,
    input [31:0] ctl_word,input ctl_valid,output ctl_ready,
    output reg [31:0] reply_word,output reg reply_valid,input reply_ready,
    output reg [47:0] raw_reply,output reg raw_valid,input raw_ready
);
    reg [47:0] bank0 [0:1023],bank1 [0:1023];
    reg [47:0] captured,q0,q1;
    reg [23:0] observed,observed_again;
    reg [9:0] addr;
    reg wr;
    assign ctl_ready=!reply_valid || reply_ready;
    always @(posedge lane_clk) begin
        if(reference_valid) observed<=reference_notice;
        observed_again<=observed;
    end

    always @(posedge clk) begin
        if(reset) begin
            addr<=0; wr<=0; captured<=0; reply_word<=0;
            reply_valid<=0; raw_valid<=0; raw_reply<=0;
        end else begin
            wr<=sample_valid;
            if(sample_valid) captured<=raw_sample;
            if(ctl_valid && ctl_ready) begin
                addr<=ctl_word[9:0];
                reply_word<=ctl_word ^ observed_again;
                reply_valid<=1;
            end else if(reply_ready) reply_valid<=0;
            if(raw_ready || !raw_valid) begin
                raw_valid<=!wr; raw_reply<=q0^q1;
            end
        end
        if(wr) begin
            bank0[addr]<=captured;
            bank1[addr]<={captured[0],captured[47:1]};
        end else begin
            q0<=bank0[addr]; q1<=bank1[addr];
        end
    end
endmodule
