`timescale 1ns/1ps
module capture_connector_tb;
    reg clk=0, reset=1, valid=0, link=1, reply=0;
    reg [31:0] tx=0, rx=0;
    wire ready, accepted;
    wire [31:0] digest;
    wire [2:0] offset;
    reg [31:0] request[0:55], response[0:47], captured[0:7];
    integer mode,t=0,bytes_held=0,index=0,i,old_head=-1,old_first=-1,old_retry=-1;
    integer reported_new=-1,consumed=-1,queried=-1,reset_unknown=-1,completed=0;
    reg [31:0] current_epoch=11, old_key=0,new_key=0;
    bridge_probe pipe(clk,reset,valid,ready,tx,accepted,digest,offset);
    always #5 clk=~clk;
    always @(posedge clk) begin
        t=t+1;
        if(accepted) completed=completed+1;
        if(reply && !link) bytes_held=bytes_held+4;
        if(reply && link) begin
            captured[index]=rx;
            index=index+1;
            if(index==8) begin
                if(captured[1]!==current_epoch) $finish_and_return(2);
                case(captured[2])
                    101: if(captured[3]===old_key) old_head=t;
                    102: if(captured[3]===old_key && captured[0][15]) begin
                        if(old_first<0) old_first=t;
                        else old_retry=t;
                    end
                    103: if(captured[3]===new_key) reported_new=t;
                    104: if(captured[3]===old_key && captured[5]==102) consumed=t;
                    105: if(captured[3]===old_key && captured[5]==104) queried=t;
                    106: if(captured[3]===old_key && captured[0][11:8]==6) reset_unknown=t;
                    default: $finish_and_return(3);
                endcase
                index=0;
            end
        end
    end
    task send;
        input integer n;
        integer k;
        begin
            for(k=0;k<8;k=k+1) begin
                @(negedge clk); valid=1; tx=request[n*8+k];
            end
            @(negedge clk); valid=0;
        end
    endtask
    task return_value;
        input integer n;
        integer k;
        begin
            for(k=0;k<8;k=k+1) begin
                @(negedge clk); reply=1; rx=response[n*8+k];
            end
            @(negedge clk); reply=0;
        end
    endtask
    initial begin
        if(!$value$plusargs("capture=%d",mode)) $finish_and_return(1);
        $readmemh("build/capture-commands.mem",request);
        $readmemh("data/capture-replies.mem",response);
        old_key=request[3];
        new_key=request[27];
        if(old_key===new_key) $finish_and_return(4);
        for(i=0;i<8;i=i+1)
            if(request[8+i]!==request[16+i]) $finish_and_return(5);
        repeat(2) @(negedge clk); reset=0;
        send(0); return_value(0);
        send(1);
        if(mode==2) link=0;
        return_value(1);
        link=1;
        send(3); return_value(2);
        send(2); return_value(1);
        send(4); return_value(3);
        send(5); return_value(4);
        @(negedge clk); reset=1; current_epoch=12;
        @(negedge clk); reset=0;
        send(6); return_value(5);
        if(completed!=7 || !(old_head<reported_new && reported_new<consumed &&
           consumed<queried && queried<reset_unknown) ||
           (mode==2 ? !(bytes_held==32 && reported_new<old_first && old_retry<0) :
                      !(bytes_held==0 && old_first<reported_new && reported_new<old_retry)))
            $finish_and_return(6);
        $display("connector case=%0d old=%h new=%h header=%0d dropped_bytes=%0d first_end=%0d next_begin=%0d retry_old_end=%0d consume=%0d queried=%0d reset_unknown=%0d",
            mode,old_key,new_key,old_head,bytes_held,old_first,reported_new,old_retry,consumed,queried,reset_unknown);
        $finish;
    end
endmodule
