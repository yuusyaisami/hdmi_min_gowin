// TMDS encoder for ONE channel (DVI 1.0 spec, 8b/10b "TMDS" coding).
//
//   de = 1 : encode 8-bit pixel value d  -> 10-bit word   (video data period)
//   de = 0 : ignore d, send one of 4 fixed control words chosen by {c1,c0}
//
// Why 10 bits?
//   step 1 (8b -> 9b): make the word have few 0/1 transitions
//                      (XOR or XNOR chain, bit 8 records which one was used)
//   step 2 (9b -> 10b): keep the number of 1s and 0s balanced over time
//                      (invert bits 7:0 when needed, bit 9 records the inversion)
//
// Output q is registered (1 clock latency).
module tmds_encoder (
    input             clk,
    input             rst_n,
    input             de,
    input      [7:0]  d,
    input             c0,
    input             c1,
    output reg [9:0]  q
);

    // ---------- step 1 : 8b -> 9b (combinational) ----------
    // d[?]にはそれぞれ1bitが入っており、それらを足し合わせてるので8が最大です。そのためn1dは4bitで足ります。
    wire [3:0] n1d = d[0] + d[1] + d[2] + d[3] + d[4] + d[5] + d[6] + d[7];
    // 1が五個以上あるか、ちょうど4個あって, d[0]が0のときに、use_xnorが1になります。（規格がそう決めています。）
    wire use_xnor  = (n1d > 4) || (n1d == 4 && d[0] == 1'b0);

    reg [8:0] qm;
    integer i;

    // @* は入力のどれかが変わったら、いつでも計算し直すという意味です。
    always @* begin
        qm[0] = d[0];
        // forは正確には、ループではなく、7行に展開される書き方の省略形を意味します。
        for (i = 1; i < 8; i = i + 1)
        // ~はXORです。aとbが違う時だけ1です。~はNotです。そのため、aとbが同じ時だけ1になるのがXNORです。
            qm[i] = use_xnor ? ~(qm[i-1] ^ d[i]) : (qm[i-1] ^ d[i]);
        qm[8] = ~use_xnor;
    end
    //step1は、8bitの色データを、XORやXNORを使って、切り替えが少なくなるように9bitに変換する処理です。

    // ---------- step 2 : 9b -> 10b (DC balance) ----------
    // cnt = （送信された「1」の数） - （送信された「0」の数）、ビデオワードごとに累積
    // signed型は符号付き整数を意味します。5bitで-16～15までの値を取ります。
    reg signed [4:0] cnt;

    // n1dは、入力の8bitの色データの中に1がいくつあるかを数えた値です。
    wire [3:0] n1q = qm[0] + qm[1] + qm[2] + qm[3] + qm[4] + qm[5] + qm[6] + qm[7];
    // 0 + n1qで5bitの符号付き整数に変換します。5bitで-16～15までの値を取りますので、これは+を意味します。
    wire signed [4:0] n1s = {1'b0, n1q};
    // 5bitの符号付10進数で8を意味します。(001000です)、n1sは0の数です。
    wire signed [4:0] n0s = 5'sd8 - n1s;

    // 次に送信する語と次のcntを計算するための変数 
    reg [9:0]        q_next;
    reg signed [4:0] cnt_next;

    always @* begin
        // 枝A, cntが0のとき、または1と0が同数のとき)
        if (cnt == 5'sd0 || n1s == n0s) begin
            // これはstep1にて、9bitをどっちで変換したかで判断している。もし1なら、下位ビットをそのまま送る際の信号でbit10は0になるため、打ち消し合い0になる。もし0なら、打ち消すためにbit10は1になる。 
            q_next[9]   = ~qm[8];// qm[9]が1のときは、下位8bitはそのまま送るので、q[9]は0
            q_next[8]   = qm[8];
            q_next[7:0] = qm[8] ? qm[7:0] : ~qm[7:0]; // qm[8]が1のときは、下位8bitはそのまま送るので、q[7:0]はそのまま, qm[8]が0のときは、下位8bitは反転して送るので、q[7:0]は反転
            if (qm[8]) cnt_next = cnt + (n1s - n0s); //1の数-0の数を足します。1のほうがおおければ、1に偏る天秤です。
            else       cnt_next = cnt + (n0s - n1s); // qm[0]が0のときは、下位8bitを反転して送るので、0の数-1の数を足します。上記とは逆です。
        // 枝B, すでに1が多いのに1が多い語、または、すでに0が多いのに0が多い語を送るときです。
        end else if ((cnt > 5'sd0 && n1s > n0s) || (cnt < 5'sd0 && n0s > n1s)) begin
            q_next   = {1'b1, qm[8], ~qm[7:0]}; // q[9]は1, q[8]はqm[8], q[7:0]は反転して送る(これは完全に偏っているため、反転して偏りを減らします。)
            cnt_next = cnt + (qm[8] ? 5'sd2 : 5'sd0) + (n0s - n1s); // qm[8]が1のとき、この1が語の中の1の数を1個増やすのに加えて、q[9]が1なので、cntを2増やす必要があります。
            // qm[8]はstep1のbitです。ここが1なら, qm[9]とqm[9]、両方が1なのでcntは+2になります。それ以降は、枝Aと同じです。
        // 枝C, それ以外、
        end else begin
            q_next   = {1'b0, qm[8], qm[7:0]}; // 反転しないで送る
            cnt_next = cnt - (qm[8] ? 5'sd0 : 5'sd2) + (n1s - n0s); //枝Bと同じ理論です。反転はしていないので、1の数が多いと、cntは増えます。0の数が多いと、cntは減ります。
        end
    end

    // ---------- output register ----------
    // deが1のときは、step2で計算したq_nextとcnt_nextを出力します。deが0のときは、制御コードを出力します。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            q   <= 10'b1101010100;
            cnt <= 5'sd0;
        end else if (de) begin
            // deが1のときは、系サインしておいたq_nextとcnt_nextを出力します。 (<= は次のクロックで値が変わることを意味します。)
            q   <= q_next;
            cnt <= cnt_next;
        end else begin
            // deが0のときは、制御コードを出力します。
            cnt <= 5'sd0;
            case ({c1, c0})
                2'b00: q <= 10'b1101010100;
                2'b01: q <= 10'b0010101011;
                2'b10: q <= 10'b0101010100;
                2'b11: q <= 10'b1010101011;
            endcase
        end
    end

endmodule
