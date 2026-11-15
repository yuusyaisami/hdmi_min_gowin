// Minimal HDMI (DVI) output for Tang Nano 20K, 1280x720 @ 60Hz, without any encrypted IP.
//
//   sys_clk 27MHz --PLL--> clk_p5 (371.25MHz) --CLKDIV/5--> clk_p (74.25MHz)
//   video_core (clk_p) : timing + color + TMDS encoding -> three 10-bit words
//   ser10 x3 + clock   : 10 bits -> 1 bit stream (clk_p5)
//   TLVDS_OBUF x4      : 1 bit -> differential pair (P/N) on the HDMI connector
//
// Structure follows the netlist of the official DVI_TX_Top (OSER10 + TLVDS_OBUF,
// clock channel = OSER10 with constant pattern 0000011111).

// 1bitの信号を送るために、2本の信号線をペアとして、送信します。これには、ノイズに強くするためといった理由があります。
// 受信側(モニター)は、Pの電圧そのものではなく、PとNの電圧差を見て、1か0かを判断します。これを差動信号といいます。
// ケーブル内ではPとNの信号は、同じようにノイズを受けます。もし、Pの電圧が上がったとしても、Nの電圧も同じように上がるので、ノイズの影響をほぼ受けません。

// pll : Phase Locked Loopの略で、入力クロックに同期して、出力クロックを作る回路です。入力クロックの周波数を変えたり、位相を変えたりすることができます。
// GowinのFPGAでは, PLLの公式があります(入力clk x (FBDIV_SEL + 1) / (IDIV_SEL + 1))。
// PLLの中身 : 27Mhzとして -> /4 -> 位相比較 -> 発信機(VC0) -> 371.25Mhz -> /55 -> 比較器へ戻る
// 入力を4で割って、出力を55で割って、位相比較器で比較して、発信機の周波数を調整することで、入力と出力の位相を合わせることができます。
// 式 : 入力側: 27 / (3+1) = 6.75MHz, 出力側: 371.25 / (54+1) = 6.75MHz, 同じ周波数になりました。 (入力 * 55 / 4 = 出力)

// deが0のときは、制御コードを送ります。制御コードは、Horizontal Sync, Vertical Sync, Data Enableの3つの信号を送るためのコードです。(tmds_encoder.vの中参照)
module top (
    input         sys_clk,
    output        tmds_clk_p,
    output        tmds_clk_n,
    output [2:0]  tmds_d_p,      // [0]=Blue [1]=Green [2]=Red
    output [2:0]  tmds_d_n
);

    wire clk_p5;     // 371.25 MHz serial clock
    wire clk_p;      //  74.25 MHz pixel clock
    wire pll_lock;
    wire rst_n = pll_lock;

    tmds_pll u_pll (
        .clkin (sys_clk),
        .clkout(clk_p5),
        .lock  (pll_lock)
    );

    CLKDIV u_clkdiv (
        .RESETN(rst_n),
        .HCLKIN(clk_p5),
        .CLKOUT(clk_p),
        .CALIB (1'b1)
    );
    defparam u_clkdiv.DIV_MODE = "5";
    defparam u_clkdiv.GSREN    = "false";

    // ---- video: three 10-bit TMDS words per pixel clock ----
    wire [9:0] tmds_b, tmds_g, tmds_r;
    video_core u_core (
        .clk(clk_p), .rst_n(rst_n),
        .tmds_b(tmds_b), .tmds_g(tmds_g), .tmds_r(tmds_r)
    );

    // ---- serializers ----
    wire ser_b, ser_g, ser_r, ser_clk;
    ser10 u_ser_b   (.pclk(clk_p), .fclk(clk_p5), .reset(~rst_n), .d(tmds_b),         .q(ser_b));
    ser10 u_ser_g   (.pclk(clk_p), .fclk(clk_p5), .reset(~rst_n), .d(tmds_g),         .q(ser_g));
    ser10 u_ser_r   (.pclk(clk_p), .fclk(clk_p5), .reset(~rst_n), .d(tmds_r),         .q(ser_r));
    ser10 u_ser_clk (.pclk(clk_p), .fclk(clk_p5), .reset(~rst_n), .d(10'b1111100000), .q(ser_clk));
    // 10'b1111100000 : d[0] is sent first, so five 0s then five 1s = a copy of the pixel clock

    // ---- differential output buffers ----
    TLVDS_OBUF u_obuf_b   (.I(ser_b),   .O(tmds_d_p[0]), .OB(tmds_d_n[0]));
    TLVDS_OBUF u_obuf_g   (.I(ser_g),   .O(tmds_d_p[1]), .OB(tmds_d_n[1]));
    TLVDS_OBUF u_obuf_r   (.I(ser_r),   .O(tmds_d_p[2]), .OB(tmds_d_n[2]));
    TLVDS_OBUF u_obuf_clk (.I(ser_clk), .O(tmds_clk_p),  .OB(tmds_clk_n));

endmodule
