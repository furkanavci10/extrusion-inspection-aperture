`timescale 1ns/1ps
module inspect_commit_tb;
    reg clk=0, reset=1, drop_partial=0, tx_valid=0, rx_valid=0, link=1;
    reg [31:0] tx=0,rx=0;
    wire ready,accepted;
    wire [31:0] digest;
    wire [2:0] idx;
    bridge_probe dut(clk,reset||drop_partial,tx_valid,ready,tx,accepted,digest,idx);
    reg[31:0] cmds[0:39], replies[0:39], words[0:7];
    integer t=0,mode,n=0,total=0,save_old=-1,lost=0,partial=0;
    integer commit_at=-1,query_at=-1,new_at=-1;
    always #10.416 clk=~clk;
    always @(posedge clk)begin
        t=t+1;
        if(accepted) total=total+1;
        if(rx_valid && !link) lost=lost+1;
        if(rx_valid && link)begin
            words[n]=rx;n=n+1;
            if(n==8)begin
                if(words[1]!==11 || words[0][11:8]!==3)$finish_and_return(2);
                case(words[2])
                    101:if(words[3]!==32'h41006)$finish_and_return(3);
                    102:if(words[3]==32'h41006 && words[4]==312 && {words[6],words[5]}==64'hdb2f735555)save_old=t;
                    103:if(words[3]==32'h41006 && words[5]==102)commit_at=t;
                    104:if(words[3]==32'h41006 && words[5]==103)query_at=t;
                    105:if(words[3]==32'h61008)new_at=t;
                    default:$finish_and_return(4);
                endcase
                n=0;
            end
        end
    end
    task send;
        input integer packet, count;
        integer j;
        begin
            for(j=0;j<count;j=j+1)begin
                @(negedge clk);tx_valid=1;tx=cmds[packet*8+j];
            end
            @(negedge clk);tx_valid=0;
        end
    endtask
    task answer;
        input integer packet;
        integer j;
        begin
            for(j=0;j<8;j=j+1)begin
                @(negedge clk);rx_valid=1;rx=replies[packet*8+j];
            end
            @(negedge clk);rx_valid=0;
        end
    endtask
    initial begin
        if(!$value$plusargs("commit_case=%d",mode))$finish_and_return(1);
        $readmemh("build/commit-cmd.mem",cmds);
        $readmemh("data/commit-reply.mem",replies);
        repeat(3)@(negedge clk);reset=0;
        send(0,8);answer(0);
        send(1,8);answer(1);
        if(mode==1)begin
            send(2,7);
            if(idx!==7 || total!=2)$finish_and_return(5);
            drop_partial=1;repeat(2)@(negedge clk);drop_partial=0;
            if(idx!==0 || total!=2)$finish_and_return(6);
            partial=1;
        end
        send(2,8);
        if(mode==2)link=0;
        answer(2);
        if(mode==2)begin
            if(commit_at>=0 || lost!=8)$finish_and_return(7);
            repeat(8)@(negedge clk);link=1;
        end
        send(3,8);answer(3);
        send(4,8);answer(4);
        if(total!=5 || !(save_old<query_at && query_at<new_at) ||
            (mode==1 ? !(partial==1 && save_old<commit_at && commit_at<query_at) :
                      !(partial==0 && commit_at<0 && lost==8)))$finish_and_return(8);
        $display("inspection commit case=%0d read_old=%0d incomplete_discard=%0d lost_confirm_reply_words=%0d old_commit=%0d original_receipt=%0d next_line=%0d",
                 mode,save_old,partial,lost,commit_at,query_at,new_at);
        $finish;
    end
endmodule
