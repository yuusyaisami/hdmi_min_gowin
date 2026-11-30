# hdmi_vscode — Tang Nano 20K, 720p HDMI (TMDS) 自作

## 使い方
1. VS Code で、このフォルダを開く（ファイル > フォルダーを開く）
2. `env.bat` の `OSS=` が自分の OSS CAD Suite の場所か確認
3. **F5**（または `Ctrl+Shift+B`） → 「Build and Flash」(ビルド → 書き込み)
   - ビルドだけ: `Ctrl+Shift+P` → `Tasks: Run Task` → `Build`
   - 書き込みだけ: `Flash`
   - シミュレーション: `Simulate`（約2分）
4. 書き込みは SRAM（電源を切ると消える）。

**重要**: `video_core.v` を直しても `.fs` は自動では変わらない。ビルド(F5)を通した `build\hdmi_min.fs` だけが新しいコードを含む。古い `.fs` を書いても画面は変わらない。

## 模様を変える
`src/video_core.v` の 2 行だけ:

    localparam PATTERN = 0;   // 0=斜め線  1=格子  2=市松模様
    localparam K = 4;         // 市松の1マスの大きさ = 2^K px

## ファイル
- `build.bat`  : yosys → nextpnr-himbaechel → gowin_pack で `build\hdmi_min.fs` を作る
- `flash.bat`  : openFPGALoader で書き込む。`.fs` をドラッグ&ドロップしてもOK
- `env.bat`    : OSS CAD Suite の場所（ここだけ編集）
- `build\`     : ログ (`yosys.log`, `nextpnr.log`) もここ
- `constraints\hdmi_min_oss.cst` : ピン割り当て

## うまくいかないとき
- `gowin_pack was not found` → OSS CAD Suite に Apicula が入っていない。`pip install apycula` 後、PATH に Scripts を通す
- `yosys failed` → `build\yosys.log` の末尾
- `nextpnr failed` → `build\nextpnr.log` の末尾
- 書き込めない → Zadig で WinUSB が入っているか（Gowin Programmer 不要）

## コード量（LOC）

2026-11-30時点の既定ブランチにあるGit管理下のソースファイルを `cloc 1.98` で集計しました。空行・コメント行、Markdown、設定・データ、ビルド出力は除外しています。生成C#はC#に合算しています。

| 言語 | コード行数 |
| --- | ---: |
| HTML | 20,659 |
| F# | 2,716 |
| Verilog-SystemVerilog | 480 |
| DOS Batch | 67 |
| Stata | 18 |

※LOCはコード行数であり、論理的な処理ステップ数とは異なります。
