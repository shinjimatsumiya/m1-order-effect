# =============================================================================
# 統計学で学ぶM-1グランプリ：出番順の効果
# Learning statistics with the M-1 Grand Prix: running-order effects
#
# 入力 Input : data/m1_scores.csv（審査員別の点数．毎年追加 / judge-level scores, updated yearly）
# 出力 Output: output/tables/*.csv, output/figures/*_{ja,en}.pdf
# 実行 Run   : リポジトリの最上位で / from the repository root:
#              Rscript R/m1_order_effect.R
# =============================================================================


# 0. 設定 / Setup ---------------------------------------------------------------

library(dplyr)
library(tidyr)
library(readr)
library(ggplot2)
library(here)   # プロジェクトの最上位を基準にパスを組む / build paths from the project root
# このスクリプトの位置を宣言し，その2つ上をプロジェクトの最上位とする．
# .Rproj がなくても，作業ディレクトリがどこでも正しい場所を指す．
# Declare where this script lives so that here() finds the project root
# even without an .Rproj file and from any working directory.
here::i_am("R/m1_order_effect.R")

# 分析に使う最後の年 / Last contest year to analyse
#   NA   ：データにあるすべての年を使う / use every year in the data
#   2025 ：2017〜2025年に絞る（ブログ記事の数値を再現）/ restrict to 2017–2025 (reproduces the blog post)
last_year <- NA

set.seed(20261220)        # 並べ替え検定の乱数 / seed for the permutation test
B <- 10000                # くじの引き直し回数 / number of re-draws

# フォント：日本語の図には日本語フォントが必要．OSに応じて自動で選ぶ．
# 見つからないフォントを指定すると，図の日本語が豆腐（□）になる．
# Fonts: Japanese figures need a CJK font, chosen here by operating system.
# A font that is not installed turns the Japanese text into empty boxes.
#   Windows: "Meiryo" / macOS: "Hiragino Sans" / Linux: "Noto Sans CJK JP"
font_ja <- switch(Sys.info()[["sysname"]],
                  Windows = "Meiryo",
                  Darwin  = "Hiragino Sans",
                  "Noto Sans CJK JP")
font_en <- font_ja  # 英字も同じ字形でそろえる / same typeface for Latin text

# 図の保存形式 / Figure format
#   "pdf"：ベクター形式（cairo_pdf，フォントを埋め込むので投稿にも使える）
#   "png"：ラスター形式（600 dpi）．ウェブで画像として貼るとき用
#   "pdf": vector (cairo_pdf with embedded fonts; journal-ready)
#   "png": raster at 600 dpi, for embedding as images on the web
fig_format <- "pdf"
png_dev    <- if (requireNamespace("ragg", quietly = TRUE)) ragg::agg_png else "png"

dir.create(here("output", "tables"),  recursive = TRUE, showWarnings = FALSE)
dir.create(here("output", "figures"), recursive = TRUE, showWarnings = FALSE)

# 配色（城西大学のスクールカラーの青を強調色にし，ほかは灰色）
# Palette: Josai University blue (#0068b7) as the single accent, neutral greys for the rest
col_accent <- "#0068b7"
col_grey   <- "#9E9E9E"
col_light  <- "#D9D9D9"
col_band   <- "#EFEFEF"
col_text   <- "#222222"


# 1. 読み込みと検算 / Read and verify -------------------------------------------

scores <- read_csv(here("data", "m1_scores.csv"), show_col_types = FALSE)
if (!is.na(last_year)) scores <- filter(scores, year <= last_year)

# 1組あたりの合計点と審査員数 / Totals and number of judges per act
acts <- scores |>
  group_by(year, slot, combo) |>
  summarise(total = sum(score), n_judges = n(), .groups = "drop")

# 各年10組・出番1〜10がそろっているか / Each year has 10 acts in slots 1–10
stopifnot(all(count(acts, year)$n == 10),
          all(acts |> group_by(year) |> summarise(ok = setequal(slot, 1:10)) |> pull(ok)))

# 大会数と対象年（図の文言にも使う）/ Number of contests and years covered (also used in labels)
years    <- sort(unique(acts$year))
n_years  <- length(years)
year_lab <- sprintf("%d–%d", min(years), max(years))
cat("対象 / Covered:", year_lab, "(", n_years, "contests )\n")

# 図の注記に載せる出典（2026年以降を含むときだけQJWebを加える）
# Sources for the figure note (QJWeb is added only when 2026 or later is included)
src_ja <- paste0("Wikipedia各大会記事，お笑いナタリー，M-1公式サイト", if (max(years) >= 2026) "，QJWeb" else "")
src_en <- paste0("Japanese Wikipedia, Owarai Natalie, official M-1 site", if (max(years) >= 2026) ", QJWeb" else "")


# 2. 指標の作成 / Construct the outcome -----------------------------------------
# 審査員数が年によって7人と9人なので，1人あたりの平均点にそろえる．
# さらに年ごとの甘さ・辛さを除くため，その年の10組の平均との差をとる．
# Judges number 7 or 9 depending on the year, so use the mean score per judge,
# then subtract that year's mean across the 10 acts (within-year deviation).

acts <- acts |>
  mutate(per_judge = total / n_judges) |>
  group_by(year) |>
  mutate(dev  = per_judge - mean(per_judge),
         rank = min_rank(desc(total))) |>
  ungroup()


# 3. 出番順ごとの平均 / Means by running order -----------------------------------

by_slot <- acts |>
  group_by(slot) |>
  summarise(mean_dev  = mean(dev),
            mean_rank = mean(rank),
            n_top3    = sum(rank <= 3),
            n_years   = n(),
            .groups = "drop")
print(by_slot, n = 10)
write_csv(by_slot, here("output", "tables", "01_by_slot.csv"))


# 4. 並べ替え検定（ランダム化推論）/ Permutation test (randomisation inference) ---
# 笑神籤で出番がランダムに決まることを利用し，各年の中で出番だけを
# B回並べ替えて，出番と点数が無関係な場合の分布を作る．
# The running order is drawn by lot, so we re-shuffle slots within each year
# B times to build the distribution under "order has no effect".

dev_by_year <- split(acts$dev, acts$year)   # 各年10組の dev / 10 devs per year
slot_by_year <- split(acts$slot, acts$year)

# 年内で出番を並べ替えることは，統計量1について言えば「各年の10組から1組を
# くじで選んで全大会分を平均する」ことと同じ．大会数ぶんの独立なくじの平均なので
# 帰無分布はほぼ釣り鐘型になり，各年の dev の和が0なので中心は0になる．
# For statistic 1, shuffling within years is the same as drawing one act per
# year at random and averaging over the years: roughly bell-shaped, centred at 0.
# 統計量1：トップバッター（出番1）の dev の平均
# Statistic 1: mean dev of the act performing first
stat_first <- function(slots) mean(mapply(function(d, s) d[s == 1], dev_by_year, slots))
# 統計量2：出番と dev の順位相関（年ごとの Spearman の平均）
# Statistic 2: mean within-year Spearman correlation between slot and dev
stat_rho <- function(slots) mean(mapply(function(d, s) cor(s, d, method = "spearman"),
                                        dev_by_year, slots))

obs_first <- stat_first(slot_by_year)
obs_rho   <- stat_rho(slot_by_year)

perm <- replicate(B, {
  s <- lapply(slot_by_year, sample)
  c(first = stat_first(s), rho = stat_rho(s))
})

perm_res <- tibble(
  statistic   = c("mean_dev_first_slot", "mean_spearman_rho"),
  observed    = c(obs_first, obs_rho),
  # 95%信頼区間とそろえて両側検定にする（帰無分布の中心は0）
  # Two-sided, to match the 95% confidence intervals (the null is centred at 0)
  p_value     = c(mean(abs(perm["first", ]) >= abs(obs_first)),
                  mean(abs(perm["rho", ]) >= abs(obs_rho))),
  null_q05    = c(quantile(perm["first", ], .05), quantile(perm["rho", ], .05)),
  null_q95    = c(quantile(perm["first", ], .95), quantile(perm["rho", ], .95)),
  n_draws     = B
)
print(perm_res)
write_csv(perm_res, here("output", "tables", "02_permutation_test.csv"))

# くじの引き直しで得たトップバッター平均の分布（0.1点刻みの度数）
# Distribution of the first slot's mean over re-draws, binned at 0.1 points
# 図と本文では「ほかの9組との差」で表す．その年の平均との差 × 10/9 で同じ順序なので p 値は変わらない．
# Shown as "difference from the other nine acts" = deviation × 10/9 (same ordering, same p-value).
to_contrast <- 10 / 9
obs_c      <- obs_first * to_contrast
null_first <- tibble(draw = perm["first", ] * to_contrast)
null_bins <- null_first |>
  mutate(bin = floor(draw * 10) / 10) |>
  count(bin, name = "n") |>
  mutate(tail = abs(bin + 0.05) >= abs(obs_c))   # 両側の裾 / both tails
write_csv(null_bins, here("output", "tables", "02b_null_distribution_bins.csv"))


# 4b. 検定の反転によるランダム化信頼区間 / Randomisation CI by test inversion ----
# 効果 τ を「トップバッター − 同じ年の他9組の平均」（審査員1人あたり）と定義する．
# 各 τ について，トップバッターの点から τ を引いて「効果なしの値」に戻し，
# 各年1組をくじで選ぶ並べ替え検定（両側）を行う．棄却されない τ の範囲が区間．
# Effect τ = first act minus the mean of the other nine in the same year (per judge).
# For each τ, remove τ from the first act, run the within-year permutation test
# (two-sided), and keep the τ values that are not rejected.

Y <- acts |> arrange(year, slot) |> pull(per_judge) |> matrix(nrow = 10) |> t()  # 大会数 x 10出番 / years x 10
# 同じ手順を出番1〜10のそれぞれに適用する（図1用）．主張の対象は出番1のみで，
# ほかの出番の区間は参考（10個の区間を並べると多重比較の問題がある）．
# The same procedure is applied to every slot (for Figure 1). Only slot 1 is the
# pre-specified hypothesis; the other intervals are descriptive (multiplicity).
contrast <- function(Y0, idx) mean((10 * Y0[cbind(seq_len(nrow(Y0)), idx)] - rowSums(Y0)) / 9)
draws    <- matrix(sample.int(10, B * nrow(Y), replace = TRUE), nrow = B)          # 各年1組 / one act per year
row_id   <- rep(seq_len(nrow(Y)), each = B)

ci_slot <- function(k) {
  tau_hat <- contrast(Y, rep(k, nrow(Y)))
  taus    <- round(seq(tau_hat - 3.5, tau_hat + 3.5, by = 0.01), 2)
  p_tau <- vapply(taus, function(tau) {
    Y0 <- Y; Y0[, k] <- Y0[, k] - tau                       # 仮説 τ を取り除く / remove hypothesised τ
    S  <- rowSums(Y0)
    Tp <- rowMeans((10 * matrix(Y0[cbind(row_id, as.vector(draws))], nrow = B) -
                    rep(S, each = B)) / 9)
    Tt <- contrast(Y0, rep(k, nrow(Y0)))
    mean(abs(Tp - mean(Tp)) >= abs(Tt - mean(Tp)))           # 両側 / two-sided
  }, numeric(1))
  tibble(slot = k, estimate = tau_hat,
         ci95_lo = min(taus[p_tau >= 0.05]), ci95_hi = max(taus[p_tau >= 0.05]),
         ci90_lo = min(taus[p_tau >= 0.10]), ci90_hi = max(taus[p_tau >= 0.10]),
         n_draws = B)
}
ci_all <- bind_rows(lapply(1:10, ci_slot))
ci_res <- filter(ci_all, slot == 1)
print(ci_all)
write_csv(ci_all, here("output", "tables", "02c_randomization_ci.csv"))


# 5. 図 / Figures ---------------------------------------------------------------

# 共通テーマ（余白の少ない，学術誌向けの簡潔な体裁）
# Shared theme: clean, journal-style layout
theme_m1 <- function(family) {
  theme_minimal(base_size = 11, base_family = family) +
    theme(
      plot.title         = element_text(face = "bold", size = 12.5, colour = col_text),
      plot.subtitle      = element_text(size = 9.5, colour = "#555555",
                                        margin = margin(b = 8)),
      plot.caption       = element_text(size = 8, colour = "#777777", hjust = 0),
      plot.title.position   = "plot",
      plot.caption.position = "plot",
      axis.title         = element_text(size = 10, colour = col_text),
      axis.text          = element_text(size = 9.5, colour = "#444444"),
      panel.grid.major.x = element_blank(),
      panel.grid.minor   = element_blank(),
      panel.grid.major.y = element_line(colour = "#EBEBEB", linewidth = 0.3),
      plot.margin        = margin(10, 14, 8, 10)
    )
}

# 図ラベル（日英）/ Figure labels in Japanese and English
# *_title と *_sub は図には描かず，本文のキャプション用の文案として残す．
# *_title and *_sub are not drawn; they are kept as draft text for captions.
lab <- list(
  ja = list(
    f1_title = sprintf("トップバッターの差は%+.2f点（95%%信頼区間 %+.2f〜%+.2f）",
                       ci_res$estimate, ci_res$ci95_lo, ci_res$ci95_hi),
    f1_sub   = "出番ごとの推定値（その出番 − 同じ年のほかの9組の平均）と95%信頼区間",
    f1_x     = "出番順（笑神籤）",
    f1_y     = "ほかの9組との差（審査員1人あたり・点）",
    f1_note  = "点：推定値　縦線：95%信頼区間　出番1以外は参考",
    f2_title = sprintf("くじを1万回引き直すと，差の大きさが%.2f点以上になるのは%.1f%%",
                       abs(obs_c), 100 * perm_res$p_value[1]),
    f2_sub   = sprintf("各年の10組から1組をくじで選び，%d大会分を平均した値を1万回つくったときの分布", n_years),
    f2_x     = sprintf("トップバッターとほかの9組との差（%d大会の平均，審査員1人あたり・点）", n_years),
    f2_y     = "回数（1万回中）",
    f2_obs   = "実際の値",
    f2_tail  = function(p) sprintf("両側でこれ以上離れる：%.1f%%", 100 * p),
    caption  = sprintf("データ：M-1グランプリ決勝 %s年（%s）", year_lab, src_ja),
    family   = font_ja
  ),
  en = list(
    f1_title = sprintf("First act minus the others: %+.2f points (95%% CI %+.2f to %+.2f)",
                       ci_res$estimate, ci_res$ci95_lo, ci_res$ci95_hi),
    f1_sub   = "Estimate for each slot (slot minus the other nine acts that year) with 95% CI",
    f1_x     = "Running order (drawn by lot)",
    f1_y     = "Difference from the other nine acts\n(points per judge)",
    f1_note  = "Dots: estimates. Lines: 95% CIs. Slots other than 1 are descriptive.",
    f2_title = sprintf("Re-drawing the lot 10,000 times: a gap of %.2f points or more occurs %.1f%% of the time",
                       abs(obs_c), 100 * perm_res$p_value[1]),
    f2_sub   = sprintf("Each draw picks one of the ten acts per year at random and averages the %d years; 10,000 draws", n_years),
    f2_x     = sprintf("First act minus the other nine acts (mean of %d finals, points per judge)", n_years),
    f2_y     = "Count (of 10,000)",
    f2_obs   = "Observed",
    f2_tail  = function(p) sprintf("As or more extreme (two-sided): %.1f%%", 100 * p),
    caption  = sprintf("Data: M-1 Grand Prix finals, %s (%s).", year_lab, src_en),
    family   = font_en
  )
)

# 図1：出番ごとの推定値と95%信頼区間（係数プロット）
# Figure 1: estimate and 95% randomisation CI for each slot (coefficient plot)
fig1 <- function(L) {
  d <- ci_all |> mutate(first = slot == 1)
  ggplot(d, aes(slot, estimate, colour = first)) +
    geom_hline(yintercept = 0, colour = "#888888", linewidth = 0.4) +
    geom_linerange(aes(ymin = ci95_lo, ymax = ci95_hi), linewidth = 0.9) +
    geom_point(size = 2.8) +
    # 推定値は区間と重ならないよう図の上端に一列で表示
    # Estimates printed in one row above the intervals
    geom_text(aes(y = max(ci95_hi) + 0.7, label = sprintf("%+.2f", estimate)),
              family = L$family, size = 3.1, fontface = "bold") +
    scale_colour_manual(values = c(`TRUE` = col_accent, `FALSE` = "#7A7A7A"), guide = "none") +
    scale_x_continuous(breaks = 1:10, expand = expansion(add = 0.4)) +
    labs(x = L$f1_x, y = L$f1_y,
         caption = paste(L$f1_note, L$caption, sep = "\n")) +
    theme_m1(L$family)
}

# 図2：くじの引き直しによる帰無分布 / Figure 2: null distribution from re-drawing the lot
fig2 <- function(L) {
  p_obs <- mean(abs(perm["first", ]) >= abs(obs_first))   # 両側 / two-sided
  ggplot(null_first, aes(draw)) +
    geom_histogram(aes(fill = abs(after_stat(x)) >= abs(obs_c)),
                   binwidth = 0.1, boundary = 0, colour = "white", linewidth = 0.15) +
    geom_vline(xintercept = c(obs_c, -obs_c), colour = col_accent, linewidth = 0.6,
               linetype = c("solid", "dashed")) +
    annotate("text", x = obs_c - 0.08, y = Inf, vjust = 1.6, hjust = 1,
             label = paste0(L$f2_obs, sprintf(" %.2f", obs_c), "\n", L$f2_tail(p_obs)),
             family = L$family, size = 3.1, colour = col_accent, lineheight = 1.05) +
    scale_fill_manual(values = c(`TRUE` = col_accent, `FALSE` = col_light), guide = "none") +
    scale_y_continuous(expand = expansion(mult = c(0, 0.08))) +
    labs(x = L$f2_x, y = L$f2_y,
         caption = L$caption) +
    theme_m1(L$family)
}

save_fig <- function(p, name, w, h) {
  path <- here("output", "figures", paste0(name, ".", fig_format))
  if (fig_format == "pdf") {
    ggsave(path, p, width = w, height = h, device = cairo_pdf, bg = "white")
  } else {
    ggsave(path, p, width = w, height = h, dpi = 600, device = png_dev, bg = "white")
  }
}

for (lang in c("ja", "en")) {
  save_fig(fig1(lab[[lang]]),       paste0("fig1_order_effect_", lang),    w = 8, h = 5)
  save_fig(fig2(lab[[lang]]),       paste0("fig2_null_distribution_", lang), w = 8, h = 4.6)
}

sessionInfo()
