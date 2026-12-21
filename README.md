# 統計学で学ぶM-1グランプリ / Learning Statistics with the M-1 Grand Prix

M-1グランプリ決勝（2017–2026年）の点数を使って，「トップバッターは不利か」を検討するためのデータとRスクリプトです．

Data and R code for a blog post that uses the scores of the M-1 Grand Prix finals (2017–2026), Japan's leading manzai comedy contest, to ask whether performing first is a disadvantage.

データは毎年追加しています．ブログ記事の数値は2017–2025年のデータにもとづき，タグ `blog-2025` の版で再現できます（下の「主な結果」も参照）．
The data are updated every year. The figures in the blog post are based on 2017–2025 and can be reproduced from the version tagged `blog-2025` (see also Main results below).

## 構成 / Structure

```
data/
  m1_scores.csv               決勝ファーストラウンドの審査員別点数 / judge-level first-round scores
m1_order_effect.Rproj         RStudioプロジェクト / RStudio project file
R/
  m1_order_effect.R           分析と図の作成（日英）/ analysis and figures (Japanese & English)
output/                       スクリプトが生成 / created by the script
  tables/  figures/
```

## 実行方法 / How to run

RStudioで `m1_order_effect.Rproj` を開いてから `R/m1_order_effect.R` を実行します．パスは `here` パッケージでプロジェクトの最上位から組んでいるので，`setwd()` は不要です．
Open `m1_order_effect.Rproj` in RStudio and run `R/m1_order_effect.R`. Paths are built from the project root with the `here` package, so no `setwd()` is needed. From a terminal, run this in the repository root:

```sh
Rscript R/m1_order_effect.R
```

必要なパッケージ / Required packages: `dplyr`, `tidyr`, `readr`, `ggplot2`, `here`（推奨 recommended: `ragg`）．
日本語の図には日本語フォントが必要です．スクリプト冒頭の `font_ja` はOSに応じて自動で選ばれます（Windows：メイリオ，macOS：ヒラギノ角ゴシック，Linux：Noto Sans CJK JP）．図の日本語が□になる場合は，`font_ja` に手元にある日本語フォント名を指定してください．
Japanese figures need a CJK font; `font_ja` is chosen by operating system (Meiryo on Windows, Hiragino Sans on macOS, Noto Sans CJK JP on Linux). If Japanese text shows as empty boxes, set `font_ja` to a Japanese font installed on your machine.
図はフォントを埋め込んだベクター形式のPDFで出力されます．PNGが必要なら `fig_format <- "png"` にします．
Figures are written as vector PDFs with embedded fonts; set `fig_format <- "png"` for 600-dpi PNGs.
スクリプト冒頭の `last_year` に年を入れると，その年までのデータに絞って計算します（`NA` ならすべての年）．
Set `last_year` at the top of the script to analyse data up to that year only (`NA` uses every year).

## データ / Data

### `m1_scores.csv`（760行 / 760 rows）

| 列 column | 内容 description |
|---|---|
| `year` | 大会年 / contest year |
| `slot` | 出番順（1–10，笑神籤で決定）/ running order (1–10, drawn by lot) |
| `combo` | コンビ名 / act name |
| `judge` | 審査員（略称）/ judge (short name) |
| `score` | 点数（100点満点）/ score (out of 100) |
| `source` | 出典URL / source URL |

### 出典と注意 / Sources and caveats

- 2017–2024年：日本語版Wikipedia「M-1グランプリ20XX」各記事．2025年：[お笑いナタリー](https://natalie.mu/owarai/award/m-1gp/2025)，[M-1グランプリ公式サイト](https://www.m-1gp.com/archive/2025/)．2026年：[QJWeb](https://qjweb.jp/news/170255/)．
  2017–2024: Japanese Wikipedia articles for each contest; 2025: Owarai Natalie and the official M-1 site; 2026: QJWeb.
- 手作業で転記したデータです．各組の合計点が公表された合計点と一致することを，データ作成時に確認しています．審査員と点数の対応は出典の表の列順に従っています．
  Transcribed by hand. Each act's total was checked against the published total when the data were compiled. Judge-score pairing follows the column order of the source tables.
- 2017–2020年，2022–2024年の審査員別点数は，[M-1グランプリ公式サイト](https://www.m-1gp.com/archive/2017/)の各年アーカイブと全件照合して一致を確認しました（2021年は公式サイトの点数が画像のため未照合）．
  Judge-level scores for 2017–2020 and 2022–2024 were cross-checked against the official M-1 archive pages and match in full (2021 not checked, as the official scores are images).
- 審査員は2023年まで7人，2024年から9人です．分析では1人あたりの平均点に直し，その年の平均との差を使います．
  There were 7 judges up to 2023 and 9 from 2024; the analysis uses the mean score per judge, centred on each year's mean.
- 笑神籤（ネタ順をくじで決める方式）が導入された2017年以降のみを対象にしています．
  Only finals since 2017, when the running order began to be drawn by lot, are included.

## 主な結果 / Main results

- 2017–2026年（10大会）：トップバッターの点数は同じ年のほかの9組より審査員1人あたり約1.18点低いが，出番を年内で1万回並べ替えた検定では両側 p ≈ 0.11，検定の反転による95%信頼区間は −2.58〜+0.27．
  2017–2026 (10 finals): the first act scores about 1.18 points per judge below the other nine acts of the same year; a within-year permutation test (10,000 re-draws) gives a two-sided p ≈ 0.11, and the 95% randomisation CI (test inversion) is −2.58 to +0.27.
- ブログ記事の数値（2017–2025年，9大会：約1.19点，p ≈ 0.13，95%信頼区間 −2.70〜+0.30）は，タグ `blog-2025` の版か，この版で `last_year <- 2025` として再現できる．
  The blog post's figures (2017–2025, nine finals: about 1.19 points, p ≈ 0.13, 95% CI −2.70 to +0.30) are reproduced by the version tagged `blog-2025`, or by this version with `last_year <- 2025`.

## 更新履歴 / Changelog

- 2026-12-21：2026年大会を追加（出典：QJWeb）．/ Added the 2026 final (source: QJWeb).
- 2026-12：ブログ記事公開時の版（2017–2025年，タグ `blog-2025`）．/ Version at the time of the blog post (2017–2025, tag `blog-2025`).

## 文献 / References

記事本文で引用している文献です（社会学評論スタイルガイドに準拠）．先行研究の整理は Arai and Okazawa (2025) を参照してください．
Works cited in the blog post, formatted following the Japanese Sociological Review style guide. For a review of earlier studies on running-order effects, see Arai and Okazawa (2025).

- Antipov, Evgeny A. and Elena B. Pokryshevskaya, 2017, "Order Effects in the Results of Song Contests: Evidence from the Eurovision and the New Wave," *Judgment and Decision Making*, 12(4): 415–9. https://doi.org/10.1017/S1930297500006288
- Arai, Real and Ryosuke Okazawa, 2025, "Is It Advantageous to Be First? Evidence from a TV Comedy Program," *Journal of Economic Behavior & Organization*, 234: 107009. https://doi.org/10.1016/j.jebo.2025.107009
- 浅川慎介・中室牧子・山口慎太郎，2026，「順序は評価を歪めるのか――大規模ピアノコンクールの観察データとフィールド実験からのエビデンス」RIETI Discussion Paper Series 26-J-010．https://www.rieti.go.jp/jp/publications/dp/26j010.pdf
- 塙幸枝，2026，「審査されているのは誰か――『M-1』の競技化がもたらしたもの」『お笑いの社会史』早川書房，170–217．https://www.hayakawa-online.co.jp/shop/g/g0000240064/
- Hernán, Miguel A. and James M. Robins, [2020] 2026, *Causal Inference: What If*, Boca Raton: Chapman & Hall/CRC. https://miguelhernan.org/whatifbook
- 松山博幸，2021，「審査のゆがみ――全日本吹奏楽コンクールを例に」『応用経済学研究』14: 45–68．https://doi.org/10.60258/jaae.14.0_45
- Rafi, Zad and Sander Greenland, 2020, "Semantic and Cognitive Tools to Aid Statistical Science: Replace Confidence and Significance by Compatibility and Surprise," *BMC Medical Research Methodology*, 20: 244. https://doi.org/10.1186/s12874-020-01105-9
- 宋財泫，「R for Political Science（第10回講義資料 分析結果の報告）」，（2026年12月17日取得，https://www.jaysong.net/r4ps/materials/macro/reporting.html）．
- Wasserstein, Ronald L. and Nicole A. Lazar, 2016, "The ASA Statement on *p*-Values: Context, Process, and Purpose," *The American Statistician*, 70(2): 129–33. https://doi.org/10.1080/00031305.2016.1154108
