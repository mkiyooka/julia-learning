# julia-learning

Julia 学習用リポジトリ。解説ドキュメント・実行可能ノートブック・動くコード・演習・小プロジェクトを 1 リポジトリにまとめている。

## セットアップ

```bash
# 1. Julia 本体（未導入なら）
curl -fsSL https://install.julialang.org | sh
juliaup add lts && juliaup default lts

# 2. 依存復元 + ノートブックカーネル登録
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. -e 'using IJulia; installkernel("JuliaLearning", "--project=@.")'

# 3. （任意）出力除去フィルタ
uvx nbstripout --install

# 4. 学習開始
julia --project=. -e 'using IJulia; notebook(dir="notebooks")'
```

## ディレクトリ構成

- `docs/` -- 読み物（10 章 + README）
- `notebooks/` -- 章ごとの実行可能ノートブック（ipynb が正本）
- `scripts/` -- 単体実行する .jl（並列・PDE・他言語連携）
- `exercises/` -- TODO 穴埋め形式の演習問題と解答
- `MiniProject/` -- lint/format/test が動く独立パッケージ

## 学習順序

| 章 | テーマ | docs | notebook | script |
| --- | -------- | ------ | ---------- | -------- |
| 00 | 環境構築 | [setup](docs/00_setup.md) | -- | -- |
| 01 | 基本文法 | [basics](docs/01_basics.md) | [nb](notebooks/01_basics.ipynb) | -- |
| 02 | Julia らしさ | [idiomatic](docs/02_idiomatic.md) | [nb](notebooks/02_idiomatic.ipynb) | -- |
| 03 | MLE | [mle](docs/03_stats_mle.md) | [nb](notebooks/03_stats_mle.ipynb) | -- |
| 04 | ベイズ | [bayes](docs/04_stats_bayes.md) | [nb](notebooks/04_stats_bayes.ipynb) | -- |
| 05 | GLM/GAM | [glm_gam](docs/05_stats_glm_gam.md) | [nb](notebooks/05_stats_glm_gam.ipynb) | -- |
| 06 | 数値解析 | [numerics](docs/06_numerics.md) | [nb](notebooks/06_numerics.ipynb) | [heat](scripts/06_heat_equation.jl) |
| 07 | シミュレーション | [sim](docs/07_simulation.md) | [nb](notebooks/07_simulation.ipynb) | [sir](scripts/07_gillespie_sir.jl), [mc](scripts/07_monte_carlo_threads.jl) |
| 08 | 機械学習 | [ml](docs/08_ml.md) | [nb](notebooks/08_ml.ipynb) | -- |
| 09 | 可視化 | [viz](docs/09_visualization.md) | [nb](notebooks/09_visualization.ipynb) | -- |
| 10 | 連携 | [interop](docs/10_interop.md) | -- | [c](scripts/interop/call_c.jl), [py](scripts/interop/call_python.jl) |

## タスクコマンド

```bash
make setup      # 依存復元 + カーネル登録
make nb         # ノートブック起動
make fmt        # コード整形
make test       # 演習の解答を検証
make strip      # ノートブック出力除去
make mini-test  # MiniProject テスト
make mini-fmt   # MiniProject 整形
```

## 環境の二層構造

- **ルート環境**: リポジトリ直下の `Project.toml` / `Manifest.toml`。notebooks / scripts / exercises の実行用。
- **MiniProject 環境**: `MiniProject/Project.toml`。開発作法の練習用。ルートとは完全に独立。

## 設計

詳細は [julia-learning-DESIGN.md](julia-learning-DESIGN.md) を参照。
