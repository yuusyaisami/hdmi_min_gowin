// Everything that runs on the pixel clock, in plain Verilog (no Gowin primitives).
//   timing generator -> pixel color -> 3 TMDS encoders -> three 10-bit words per clock
//
// Channel assignment (DVI): channel 0 = Blue (+HSYNC/VSYNC in blanking),
//                           channel 1 = Green, channel 2 = Red.い


// 各クロックごとの、描写されるときの色を決めてそれをHDMI用の10bitの信号3本に変換して出している場所です。
module video_core (
    input         clk,        // pixel clock (74.25 MHz)
    input         rst_n,
    output [9:0]  tmds_b,     // 青チャネルです。10bitの語 (HDMIのデータ0に値します)
    output [9:0]  tmds_g,     // 緑チャネルです。データ1
    output [9:0]  tmds_r      // 赤チャネルです。データ2 出力が10bitなのは色(8bit)をTMDS符号化した後の形だからです。
);
//TMDS符号化とは？ 二本の信号線をペアとして、電位差でデータを伝達する差動信号を採用したTMDSを使用するために、8bitの色データを10bitに変換することをTMDS符号化と呼びます。
    wire [10:0] x; // 11bitです。 今この瞬間に書いているピクセルの座標xです。0〜1649までの値を取ります。
    wire [9:0]  y; // 10bitです。 今この瞬間に書いているピクセルの座標yです。0〜749までの値を取ります。
    wire        de_w, hs_w, vs_w; //それぞれtiming_720pモジュールから出てくる、Horizontal Sync、Vertical Sync、Data Enableです。 wireで受け取るので、そのままの生データという意味でwを付けています。wireってこと

    //wireとは : 信号線のことです。データを伝達するための物理的な配線です。

    timing_720p u_timing ( // timing_720pモジュールをインスタンス化しています。
        .clk(clk), .rst_n(rst_n),
        .x(x), .y(y), .de(de_w), .hs(hs_w), .vs(vs_w) // timing_720pモジュールの出力をwireで受け取っています。(配線のコードです)
    );


    reg [7:0] r, g, b; // それぞれ赤、緑、青の色の値を8bitで保持するレジスタです。0～255までの値を取ります。

    // mapを定義
    reg [2:0] map[0:31]; // 3bitの値を32個保持する配列です。0〜31までの番号に対して、3bitの値を保持します。
    initial begin
        // 行0: アドレス 0〜7
        map[0]=3'd0;  map[1]=3'd1;  map[2]=3'd2;  map[3]=3'd3;  map[4]=3'd4;  map[5]=3'd5;  map[6]=3'd6;  map[7]=3'd7;
        // 行1: アドレス 8〜15
        map[8]=3'd7;  map[9]=3'd6;  map[10]=3'd5; map[11]=3'd4; map[12]=3'd3; map[13]=3'd2; map[14]=3'd1; map[15]=3'd0;
        // 行2: アドレス 16〜23
        map[16]=3'd0; map[17]=3'd0; map[18]=3'd0; map[19]=3'd0; map[20]=3'd7; map[21]=3'd7; map[22]=3'd7; map[23]=3'd7;
        // 行3: アドレス 24〜31
        map[24]=3'd1; map[25]=3'd1; map[26]=3'd3; map[27]=3'd3; map[28]=3'd1; map[29]=3'd1; map[30]=3'd3; map[31]=3'd3;
    end

    reg [10:0] sx = 0;
    reg vs_prev;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin sx <= 0; vs_prev <= 0; end
        else begin
            vs_prev <= vs_w;
            if (vs_w && !vs_prev) sx <= sx + 11'd1;
        end
    end
    wire [10:0] mx = x + sx;
    wire [9:0]  my = y + sy;

    wire [2:0] tile = map[{my[5:4], mx[6:4]}]; // x座標の上位3bitを使って、map配列から3bitの値を取得します。これにより、x座標に応じた色のパターンを作ることができます。
    reg  [2:0] xb1;   // growで座標がひとつずれるので、合わせるためのレジスタです。
    reg  [2:0] tile1;
    
    // フォント
    reg [7:0] font[0:63];
    initial begin
        // タイル0: 空白
        font[ 0] = 8'b00000000;
        font[ 1] = 8'b00000000;
        font[ 2] = 8'b00000000;
        font[ 3] = 8'b00000000;
        font[ 4] = 8'b00000000;
        font[ 5] = 8'b00000000;
        font[ 6] = 8'b00000000;
        font[ 7] = 8'b00000000;
        // タイル1: F
        font[ 8] = 8'b11111100;
        font[ 9] = 8'b11000000;
        font[10] = 8'b11000000;
        font[11] = 8'b11111000;
        font[12] = 8'b11000000;
        font[13] = 8'b11000000;
        font[14] = 8'b11000000;
        font[15] = 8'b00000000;
        // タイル2: 枠
        font[16] = 8'b11111111;
        font[17] = 8'b10000001;
        font[18] = 8'b10000001;
        font[19] = 8'b10000001;
        font[20] = 8'b10000001;
        font[21] = 8'b10000001;
        font[22] = 8'b10000001;
        font[23] = 8'b11111111;
        // タイル3: 斜め
        font[24] = 8'b10000000;
        font[25] = 8'b01000000;
        font[26] = 8'b00100000;
        font[27] = 8'b00010000;
        font[28] = 8'b00001000;
        font[29] = 8'b00000100;
        font[30] = 8'b00000010;
        font[31] = 8'b00000001;
        // タイル4: 十字
        font[32] = 8'b00011000;
        font[33] = 8'b00011000;
        font[34] = 8'b00011000;
        font[35] = 8'b11111111;
        font[36] = 8'b11111111;
        font[37] = 8'b00011000;
        font[38] = 8'b00011000;
        font[39] = 8'b00011000;
        // タイル5: 市松
        font[40] = 8'b10101010;
        font[41] = 8'b01010101;
        font[42] = 8'b10101010;
        font[43] = 8'b01010101;
        font[44] = 8'b10101010;
        font[45] = 8'b01010101;
        font[46] = 8'b10101010;
        font[47] = 8'b01010101;
        // タイル6: 矢印
        font[48] = 8'b00010000;
        font[49] = 8'b00111000;
        font[50] = 8'b01111100;
        font[51] = 8'b11111110;
        font[52] = 8'b00010000;
        font[53] = 8'b00010000;
        font[54] = 8'b00010000;
        font[55] = 8'b00010000;
        // タイル7: 円
        font[56] = 8'b00111100;
        font[57] = 8'b01111110;
        font[58] = 8'b11111111;
        font[59] = 8'b11111111;
        font[60] = 8'b11111111;
        font[61] = 8'b11111111;
        font[62] = 8'b01111110;
        font[63] = 8'b00111100;
    end
    wire [7:0] grow;
    always @(posedge clk) begin
        grow <= font[{tile, my[3:1]}]; 
        tile1 <= tile; // tile1はtileを一個ずらしたものです。
        xb1 <= mx[3:1]; // xb1はx[3:1]を一個ずらしたものです。(ずらすというのは一個前のクロックの値を保持するという意味です。)
    end
    wire       gpix = grow[~xb1]; // x座標の上位3bitを使って、growから1bitの値を取得します。これにより、x座標に応じた絵のパターンを作ることができます。

    // palletを定義
    reg [23:0] pal;
    always @* begin
        case (tile1) // 0〜7の番号
            3'd0:    pal = 24'hFF0000;   // 赤
            3'd1:    pal = 24'hFF8000;   // 橙
            3'd2:    pal = 24'hFFFF00;   // 黄
            3'd3:    pal = 24'h00FF00;   // 緑
            3'd4:    pal = 24'h00FFFF;   // 水色
            3'd5:    pal = 24'h0000FF;   // 青
            3'd6:    pal = 24'hFF00FF;   // 紫
            default: pal = 24'h808080;   // 灰色
        endcase
    end
    reg       de1,hs1,vs1; // growが一クロックずれているので、全体をずらすための変数。
    reg       de, hs, vs; // timing_720pモジュールから出てくる、Horizontal Sync、Vertical Sync、Data Enableを保持するレジスタです。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            r <= 0; g <= 0; b <= 0; // 色の値を0に初期化します。
            de1 <= 0; hs1 <= 0; vs1 <= 0; // レジスタを0に初期化します。
            de <= 0; hs <= 0; vs <= 0; // 各レジスタを0に初期化します。
        end else begin
            de1 <= de_w;            // de/hs/vs は、カラーと同じ 1 クロック分遅延する
            hs1 <= hs_w;
            vs1 <= vs_w;

            // 遅れさせたほうを代入
            de <= de1;
            hs <= hs1;
            vs <= vs1;

            // ここは何色をどこに塗るかを決める部分です。
            //if (x == y) {r, g, b} <= 24'hFFFFFF; // 8bit * 3 = 24bitで白を意味します。
            //else        {r, g, b} <= 24'h000080;

            // 格子状に表示されるスクリプトです
            //if(x[4:0] == 1'b1 || y[4:0] == 1'b1) {r, g, b} <= 24'hFFFFFF; // 8bit * 3 = 24bitで白を意味します。
            //else        {r, g, b} <= 24'h000080; // 8bit * 3 = 24bitで青を意味します。

            // 市松模様で表示されるスクリプトです。
            //if(x[4] == 1'b1 ^ y[4] == 1'b1) {r, g, b} <= 24'hFFFFFF; // 8bit * 3 = 24bitで白を意味します。
            //else        {r, g, b} <= 24'h000080; // 8bit * 3 = 24bitで青を意味します。

            // 段階的な色の変化を表現します(下位4bitを無視しているので、段階的に色が変化しているように見えます)
            //{r, g, b} <= {x[10:4], 1'b0, y[9:4], 2'b0, 8'h00}; // 8bit * 3 = 24bitで白を意味します。

            // palletを使って、色を決めるスクリプトです。
            //{r, g, b} <= pal; // 8bit * 3 = 24bitで白を意味します。

            // マスの中を各仕組みです。
            //{r, g, b} <= (x[3:0] == y[3:0]) ? 24'hFFFFFF : pal;

            // 色を決める行を次にします。
            {r, g, b} <= (gpix) ? 24'hFFFFFF : pal; // マスの中に絵を描く仕組みです。
        end
    end

    //TMDSの10bitである理由について、
    // 8bitの色データを送る際に、010101のようなデータが続くと、ノイズが出やすくなります。そこでXORやXNORをつなぎなおして、切り替えを減らします。(01010101(0x55)は(00110011)になります)
    // さらに、1と0が偏ると平均電圧が片方に寄ってしまうので、10bitとして、偏り具合を見て、下位8bitをビット反転して送ります。10本目のビットに反転したかどうかを記録します。

    //8bit(色データ) + 1bit(切り替わりを減らすのにどの方法を使ったか) + 1bit(偏り具合を見て、下位8bitをビット反転したかどうか) = 10bitになります。
    // また, 10bitの語のの秋を使って、制御コード(H_SYNC, V_SYNC)を送ることもできます。

    // ---- TMDS encoders ----　// TMDS符号化器を3つインスタンス化しています。
    tmds_encoder u_enc_b (.clk(clk), .rst_n(rst_n), .de(de), .d(b), .c0(hs),   .c1(vs),   .q(tmds_b));
    tmds_encoder u_enc_g (.clk(clk), .rst_n(rst_n), .de(de), .d(g), .c0(1'b0), .c1(1'b0), .q(tmds_g));
    tmds_encoder u_enc_r (.clk(clk), .rst_n(rst_n), .de(de), .d(r), .c0(1'b0), .c1(1'b0), .q(tmds_r));

endmodule
