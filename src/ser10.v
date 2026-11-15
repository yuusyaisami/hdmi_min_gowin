// 10:1 serializer using the Gowin OSER10 hard primitive.
//   d[0] is sent first (TMDS sends the LSB first).
//   PCLK = pixel clock (74.25 MHz), FCLK = 5x pixel clock (371.25 MHz).
//   OSER10 outputs on both edges of FCLK, so 10 bits go out per PCLK period.
// Same parameters as the official DVI_TX netlist (GSREN=false, LSREN=true).
module ser10 (
    input        pclk,
    input        fclk,
    input        reset,     // active high
    input  [9:0] d,
    output       q
);
    // OSER10がDDRの処理をすべて行っています。ここでは、d[0]～d[9]を順番に出力するだけです。d[0]が最初に出ます。
    // DDRとは : Double Data Rateの略で、クロックの立ち上がりと立ち下がりの両方でデータを送る方式です。これにより、1クロック周期で2倍のデータを送ることができます。(本来は1クロックは立ち上がりのみで見ます。)
    OSER10 u_oser (
        .Q(q),
        .D0(d[0]), .D1(d[1]), .D2(d[2]), .D3(d[3]), .D4(d[4]),
        .D5(d[5]), .D6(d[6]), .D7(d[7]), .D8(d[8]), .D9(d[9]),
        .PCLK(pclk), // (FCLK / 5)で作ります。
        .FCLK(fclk),
        .RESET(reset)
    );
    defparam u_oser.GSREN = "false";
    defparam u_oser.LSREN = "true";
endmodule
