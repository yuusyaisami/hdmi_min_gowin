`timescale 1ns/1ps
// Decode the three 10-bit TMDS words back to pixels / sync signals and check them
// against what the screen should look like (dark blue + white diagonal x==y).
// The decoder is written from the spec and is independent from the encoder.
module tb_video_core;

    reg clk = 0;
    reg rst_n = 0;
    always #5 clk = ~clk;

    wire [9:0] qb, qg, qr;
    video_core dut (.clk(clk), .rst_n(rst_n), .tmds_b(qb), .tmds_g(qg), .tmds_r(qr));

    // ---- decoder functions ----
    function is_ctrl;
        input [9:0] q;
        begin
            is_ctrl = (q == 10'b1101010100) || (q == 10'b0010101011) ||
                      (q == 10'b0101010100) || (q == 10'b1010101011);
        end
    endfunction

    function [1:0] dec_ctrl;     // {c1,c0}
        input [9:0] q;
        begin
            case (q)
                10'b1101010100: dec_ctrl = 2'b00;
                10'b0010101011: dec_ctrl = 2'b01;
                10'b0101010100: dec_ctrl = 2'b10;
                default:        dec_ctrl = 2'b11;
            endcase
        end
    endfunction

    function [7:0] dec_video;
        input [9:0] q;
        reg [7:0] t, r;
        integer k;
        begin
            t = q[9] ? ~q[7:0] : q[7:0];
            r[0] = t[0];
            for (k = 1; k < 8; k = k + 1)
                r[k] = q[8] ? (t[k] ^ t[k-1]) : ~(t[k] ^ t[k-1]);
            dec_video = r;
        end
    endfunction

    function integer disparity;   // (#1) - (#0)
        input [9:0] q;
        integer k, n;
        begin
            n = 0;
            for (k = 0; k < 10; k = k + 1) n = n + (q[k] ? 1 : -1);
            disparity = n;
        end
    endfunction

    // ---- checker ----
    integer cyc = 0, errs = 0;
    integer col = 0, row = 0;
    integer frames = 0;           // frames whose start was detected
    reg     locked = 0, prev_vid = 0, prev_vs = 0, seen_vs = 0;
    integer last_vs_rise = -1;
    integer hs_run = 0;
    integer total_video_words = 0;
    integer db = 0, dg = 0, dr = 0, maxd = 0;

    reg        isv;
    reg [1:0]  cb;
    reg [23:0] expct;
    reg [23:0] got;

    always @(posedge clk) begin
        if (rst_n) begin
            cyc = cyc + 1;
            isv = !is_ctrl(qb);
            if (is_ctrl(qb) != is_ctrl(qg) || is_ctrl(qg) != is_ctrl(qr)) begin
                errs = errs + 1;
                if (errs < 10) $display("ERR cyc=%0d: channels disagree on video/control", cyc);
            end

            if (!isv) begin
                cb = dec_ctrl(qb);
                if (dec_ctrl(qg) !== 2'b00 || dec_ctrl(qr) !== 2'b00) begin
                    errs = errs + 1;
                    if (errs < 10) $display("ERR cyc=%0d: green/red control not 00", cyc);
                end
                // vsync = c1, hsync = c0
                if (cb[1] && !prev_vs) begin
                    if (last_vs_rise >= 0 && (cyc - last_vs_rise) != 1650*750) begin
                        errs = errs + 1;
                        $display("ERR vsync period = %0d (expected %0d)", cyc - last_vs_rise, 1650*750);
                    end
                    last_vs_rise = cyc;
                    seen_vs = 1;
                end
                prev_vs = cb[1];
                if (cb[0]) hs_run = hs_run + 1;
                else begin
                    if (hs_run != 0 && hs_run != 40) begin
                        errs = errs + 1;
                        $display("ERR hsync width = %0d (expected 40)", hs_run);
                    end
                    hs_run = 0;
                end
                if (prev_vid && locked) begin       // a row just ended
                    if (col != 1280) begin
                        errs = errs + 1;
                        $display("ERR row %0d has %0d pixels", row, col);
                    end
                    row = row + 1;
                    col = 0;
                end
            end else begin
                total_video_words = total_video_words + 1;
                if (!prev_vid) begin                // first word of a row
                    db = 0; dg = 0; dr = 0;
                    if (seen_vs) begin              // first row of a new frame
                        if (locked && row != 720) begin
                            errs = errs + 1;
                            $display("ERR frame had %0d rows (expected 720)", row);
                        end
                        locked = 1;
                        frames = frames + 1;
                        row = 0; col = 0;
                        seen_vs = 0;
                    end
                end
                if (locked) begin
                    got   = {dec_video(qr), dec_video(qg), dec_video(qb)};
                    expct = (col == row) ? 24'hFFFFFF : 24'h000080;
                    if (got !== expct) begin
                        errs = errs + 1;
                        if (errs < 10) $display("ERR (x=%0d,y=%0d): got %h expected %h", col, row, got, expct);
                    end
                    col = col + 1;
                end
                db = db + disparity(qb);
                dg = dg + disparity(qg);
                dr = dr + disparity(qr);
                if (db > maxd) maxd = db;  if (-db > maxd) maxd = -db;
                if (dg > maxd) maxd = dg;  if (-dg > maxd) maxd = -dg;
                if (dr > maxd) maxd = dr;  if (-dr > maxd) maxd = -dr;
            end
            prev_vid = isv;

            if (frames == 3) begin
                $display("-----------------------------------------");
                $display("frames started : %0d (2 full frames were checked)", frames);
                $display("video words    : %0d", total_video_words);
                $display("max |running disparity| in a row : %0d", maxd);
                $display("errors         : %0d", errs);
                if (errs == 0) $display("RESULT: PASS");
                else           $display("RESULT: FAIL");
                $finish;
            end
        end
    end

    initial begin
        #100 rst_n = 1;
    end

endmodule
