// 1280x720 @ 60Hz video timing generator.
// One clock = one pixel (pixel clock = 74.25 MHz).
//
//   x: 0..1279 visible | 1280..1389 front porch (110) | 1390..1429 sync (40) | 1430..1649 back porch (220)
//   y: 0..719  visible | 720..724   front porch (5)   | 725..729  sync (5)   | 730..749  back porch (20)
//
// Total = 1650 x 750 clocks per frame. 1650*750*60 = 74,250,000 Hz.
module timing_720p (
    input             clk,
    input             rst_n,
    output reg [10:0] x,      // 0..1649
    output reg [9:0]  y,      // 0..749
    output            de,     // 1 while (x,y) is inside the visible area
    output            hs,     // 1 during horizontal sync (positive polarity)
    output            vs      // 1 during vertical sync   (positive polarity)
);
    // H_VIS: H_Visibleで一行のうち絵が出る部分を意味します。(1280ピクセルは絵が出る)
    // H_FP : H_FrontPorchで絵が終わってから、次の同期パルスが出るまでの空白ピクセル(110は同期パルスが出るまでに余白があります)
    // H_Sync: 同期パルスの長さ(hsの長さ)    同期パルス = 今戻れの合図
    // H_BP  : BackPorchで同期パルスが終わってから次の絵が出るまでの余白ピクセル
    // H_TOTAL: VIS + FP + SYNC + BPの合計

    // もともとはブラウン管の電子ビームが戻るまでの時間だったか、HDMIでもこの仕組みは採用されており、指定が必要らしい
    // 以下の数値は720p60fpsの規格から引っ張ってきた数値です。
    localparam H_VIS = 1280, H_FP = 110, H_SYNC = 40, H_BP = 220, H_TOTAL = 1650;
    localparam V_VIS = 720,  V_FP = 5,   V_SYNC = 5,  V_BP = 20,  V_TOTAL = 750;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x <= 0;
            y <= 0;
        end else if (x == H_TOTAL - 1) begin
            x <= 0;
            if (y == V_TOTAL - 1) y <= 0;
            else                  y <= y + 1;
        end else begin
            x <= x + 1;
        end
    end

    assign de = (x < H_VIS) && (y < V_VIS);
    assign hs = (x >= H_VIS + H_FP) && (x < H_VIS + H_FP + H_SYNC);
    assign vs = (y >= V_VIS + V_FP) && (y < V_VIS + V_FP + V_SYNC);

endmodule
