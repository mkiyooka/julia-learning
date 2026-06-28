# Julia 入門書 — 既存のPython/C++/Rust/Rユーザーのための実践ガイド

本書は、すでにPython・C++・Rust・Rなどで開発経験があるエンジニアが、Juliaを「もう一つの実用言語」として習得することを目的とした入門書です。特に**数値計算・統計モデリング・モンテカルロシミュレーション**を主眼に置いています。

## 想定読者

- Pythonの `uv`、Rustの `cargo`/`rustup` のようなツール体系に慣れている
- 統計（最尤推定・ベイズ）や数値解析の素養がある
- 状態遷移の多いシミュレーションでPythonの速度に不満を感じている

## 構成と順序

ご要望のトピックを、学習効率の観点から以下の順に並べ替えています。先に環境と文法を固めてから実例に入り、最後に他言語との比較・連携を扱います。

| # | ファイル | 内容 |
|---|---------|------|
| 0 | [00_setup.md](00_setup.md) | 開発環境管理（juliaup, Pkg, Project.toml/Manifest.toml）、LSP、formatter、lint、デバッガ、REPL/Jupyter、VSCode/Zed拡張 |
| 1 | [01_basics.md](01_basics.md) | 基本文法：型、関数、制御構文、配列、多重ディスパッチの基礎 |
| 2 | [02_idiomatic.md](02_idiomatic.md) | Juliaらしいコーディング：多重ディスパッチ設計、型安定性、ブロードキャスト、パフォーマンスの勘所 |
| 3 | [03_stats_mle.md](03_stats_mle.md) | 統計①：最尤推定によるパラメータ推定 |
| 4 | [04_stats_bayes.md](04_stats_bayes.md) | 統計②：ベイズ推定（単一/階層モデル、MCMC、ADVI、Turing.jl） |
| 5 | [05_stats_glm_gam.md](05_stats_glm_gam.md) | 統計③：一般化線形モデル（GLM）・一般化加法モデル（GAM） |
| 6 | [06_numerics.md](06_numerics.md) | 数値解析：数値積分、連立一次方程式、微分方程式（熱伝導・波動） |
| 7 | [07_simulation.md](07_simulation.md) | 状態遷移を伴うシミュレーション（離散イベント・モンテカルロ・型安定な状態機械） |
| 8 | [08_ml.md](08_ml.md) | 機械学習・予測（Flux.jl, MLJ.jl, 勾配ブースティング） |
| 9 | [09_visualization.md](09_visualization.md) | 可視化ライブラリ比較（Plots.jl, Makie.jl, Gadfly.jl, AlgebraOfGraphics.jl） |
| 10 | [10_interop.md](10_interop.md) | 他言語との比較・使い分け・連携（C/C++/Python/R/Rust） |

## 進め方の推奨

1. まず **00 → 01 → 02** を通読して言語の骨格をつかむ
2. 自分の関心領域（統計なら 03–05、数値解析なら 06、シミュレーションなら 07）に進む
3. 既存資産との接続が必要になったら **10** を参照

## 動作環境

本書のコードは **Julia 1.11 LTS 系**を想定しています。バージョンは `00_setup.md` の方法で固定してください。
