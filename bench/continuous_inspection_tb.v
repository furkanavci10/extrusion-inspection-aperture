`timescale 1ns/1ps
module continuous_inspection_tb;
    reg clk=0, sample_valid=0, revision_valid=0, line_start=0, line_end=0;
    reg quality_clk=0, quality_run=1, quality_valid=0;
    reg [23:0] quality_word=0, saved_header=0;
    reg [7:0] capture_slot=0;
    integer quality_receive=0, quality_stop=0, next_notice=-1;
    reg [39:0] raw=0;
    reg [15:0] line_key=0, notice_key=0;
    reg [7:0] profile=0;
    reg [9:0] column=0,effective_column=0;
    reg old_read=0,read_valid=0,read_ready=1,link=1,tail_consume=0;
    reg [39:0] first_line_saved=0;
    reg [39:0] old_raw=40'hdb2f735555;
    reg [31:0] file_ticket=32'h00041006;
    integer mode,t=0,i,edge_seen=-1,notice_at=-1,line3_first=-1,noticed_open=-1;
    integer counts[0:2], read_once=-1, second_read=-1,link_loss=0, received_ack=-1;
    always #10.416 clk=~clk;
    initial begin #4.5; forever #13.889 if(quality_run) quality_clk=~quality_clk;end
    always @(posedge quality_clk) if(quality_valid) begin
        quality_receive=quality_receive+1;
        if(quality_receive==1) saved_header=quality_word;
        if(quality_receive==2) begin
            if(quality_word[15:0]!==16'h0538 || quality_word[23:16]!==capture_slot)
                $finish_and_return(8);
            notice_at=t;
            noticed_open=(saved_header==24'h041006 && capture_slot-edge_seen<=12);
        end
        if(quality_receive==4) begin
            if(quality_word[15:0]!==16'h0409) $finish_and_return(9);
            next_notice=t;
        end
    end
    always @(posedge clk) begin
        t=t+1;
        if(!quality_run) quality_stop=quality_stop+1;
        if(line_start && line_key==16'h1008) line3_first=t;
        if(sample_valid) begin
            counts[line_key-16'h1006]=counts[line_key-16'h1006]+1;
            if(line_key==16'h1006 && column==312) begin
                first_line_saved=raw;
                edge_seen=t;
            end
            if((line_key==16'h1006 && profile!==4) ||
               (line_key==16'h1007 && profile!==5) || (line_key==16'h1008 && profile!==6))
                $finish_and_return(3);
        end
        if(old_read && !link) link_loss=link_loss+1;
        if(read_valid && read_ready && link) begin
            if(file_ticket!=32'h00041006 || old_raw!==first_line_saved) $finish_and_return(4);
            if(read_once<0) read_once=t;
            else second_read=t;
        end
        if(tail_consume && link) begin
            if(second_read<0) $finish_and_return(7);
            received_ack=t;
        end
    end
    task send_quality;
        input [23:0] word_data;
        begin
            @(negedge quality_clk);quality_valid=1;quality_word=word_data;
            @(posedge quality_clk);#1 quality_valid=0;
        end
    endtask
    initial begin
        if(!$value$plusargs("inspection=%d",mode)) $finish_and_return(1);
        for(i=0;i<3;i=i+1) counts[i]=0;
        fork
        begin
            repeat(mode==1?90:92) @(negedge clk);
            send_quality(24'h041006);
            capture_slot=edge_seen+(mode==1?12:13);
            send_quality({capture_slot,16'h0538});
            if(mode==1)begin
                quality_run=0;
                repeat(12) @(negedge clk);
                quality_run=1;
            end
            repeat(400) @(negedge clk);
            send_quality(24'h061008);
            send_quality(24'h000409);
        end
        begin
        for(i=0;i<583;i=i+1) begin
            @(negedge clk);
            line_start=i==0 || i==208 || i==416;
            line_end=i==160 || i==368 || i==576;
            line_key=i<208?16'h1006:(i<416?16'h1007:16'h1008);
            profile=i<208?4:(i<416?5:6);
            sample_valid=(i%208)<160;
            column=(i%208)*4;
            raw=column==312?40'hdb2f735555:(40'h8151bda898 ^ i);
            link=(mode==1 || i<400 || i>=444);
            old_read=i>=388 && i<=460;
            read_valid=i==394 || i==455;
            tail_consume=i==456;
        end
        end
        join
        if(counts[0]!=160 || counts[1]!=160 || counts[2]!=160 ||
           noticed_open!=(mode==1) || read_once>=line3_first || second_read<=line3_first ||
           received_ack<=second_read || next_notice<=line3_first ||
           (mode==1?(link_loss!=0 || quality_stop<11 || quality_stop>12):(link_loss!=44 || quality_stop!=0))) $finish_and_return(5);
        $display("inspection case=%0d raw_words_per_line=%0d/%0d/%0d seam=%0d source_capture_slot=%0d sampled_slot=%0d valid_original=%0d first_old=%0d third_line=%0d original_reread=%0d ack=%0d absent_usb=%0d quality_stop=%0d next_quality=%0d",
            mode,counts[0],counts[1],counts[2],edge_seen,capture_slot,notice_at,noticed_open,
            read_once,line3_first,second_read,received_ack,link_loss,quality_stop,next_notice);
        $finish;
    end
endmodule
