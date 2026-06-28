# julia-learning リポジトリ設計文書

Julia学習用コンテンツ（解説ドキュメント・実行可能ノートブック・動くコード・演習・小プロジェクト）を1リポジトリにまとめるための設計。

## 設計方針（決定事項）

| 項目 | 決定 | 理由 |
|------|------|------|
| 環境管理 | **juliaup + Pkg のみ**（pixiなし） | Juliaは標準で環境・依存・ロックが完結。学習用途では外部ツール不要 |
| ノートブック正本 | **ipynb を直接編集**、出力は nbstripout で自動除去 | 編集体験が素直。Git差分の汚染は出力除去で解決 |
| 小プロジェクト | **同一リポに同居**（`MiniProject/`） | Juliaのネスト環境で完全に独立した lint/format/test が動く。別リポ不要 |
| CI | **なし** | 要件どおり。ローカルで `make` 相当のタスクを提供 |
| Python/R/C++連携 | scripts内にサンプル配置。Cは system gcc、Python は CondaPkg 自動管理 | pixiなしで連携可能 |

### なぜ pixi が不要か

- **Julia本体**: juliaup がクロスプラットフォームにバージョン管理（rustup相当）
- **Julia依存**: Pkg が `Project.toml`/`Manifest.toml` でロック（cargo相当）
- **C連携**: `ccall` はシステムの `gcc`/`g++` でビルドした `.so`/`.dylib` を直接呼ぶだけ。追加ツール不要
- **Python連携**: `PythonCall.jl` が `CondaPkg.jl` 経由で専用のPython環境を自動構築・固定（プロジェクト内に閉じる）

pixiが要るのは「conda-forgeのCライブラリ群やPython/Rを単一ロックで厳密管理したい」ケース。学習用リポジトリではその要件がないため、導入しない。

---

## ディレクトリ構成

```
julia-learning/
├── README.md                      # 入口：学習順序・セットアップ・タスク一覧
├── DESIGN.md                      # 本設計文書
├── Project.toml                   # ルート環境（ノートブック/スクリプト実行用の依存）
├── Manifest.toml                  # バージョン固定（コミットする）
├── Makefile                       # format/test/strip 等のタスク入口（任意・後述）
├── .gitignore
├── .JuliaFormatter.toml           # リポジトリ全体のフォーマッタ設定
├── .pre-commit-config.yaml        # nbstripout 等を commit 時に自動実行（任意）
│
├── docs/                          # 読み物（既存の10章 + README）
│   ├── README.md                  # docs目次（既存）
│   ├── 00_setup.md
│   ├── 01_basics.md
│   ├── 02_idiomatic.md
│   ├── 03_stats_mle.md
│   ├── 04_stats_bayes.md
│   ├── 05_stats_glm_gam.md
│   ├── 06_numerics.md
│   ├── 07_simulation.md
│   ├── 08_ml.md
│   ├── 09_visualization.md
│   └── 10_interop.md
│
├── notebooks/                     # 章ごとの実行可能ノートブック（ipynbが正本）
│   ├── README.md                  # 起動方法・カーネル設定
│   ├── 01_basics.ipynb
│   ├── 02_idiomatic.ipynb
│   ├── 03_stats_mle.ipynb
│   ├── 04_stats_bayes.ipynb
│   ├── 05_stats_glm_gam.ipynb
│   ├── 06_numerics.ipynb
│   ├── 07_simulation.ipynb
│   ├── 08_ml.ipynb
│   └── 09_visualization.ipynb
│
├── scripts/                       # 単体実行する .jl（ノートブック向きでない例）
│   ├── README.md
│   ├── 06_heat_equation.jl        # julia --project=. scripts/06_heat_equation.jl
│   ├── 07_gillespie_sir.jl
│   ├── 07_monte_carlo_threads.jl  # スレッド並列の例（-t auto で起動）
│   └── interop/                   # 他言語連携（10章対応）
│       ├── README.md
│       ├── c/
│       │   ├── add.c              # extern "C" のサンプル
│       │   └── build.sh           # gcc -shared -fPIC でビルド
│       ├── call_c.jl              # ccall で add.c を呼ぶ
│       └── call_python.jl         # PythonCall で numpy を呼ぶ
│
├── exercises/                     # 演習（問題と解答を分離）
│   ├── README.md                  # 取り組み方
│   ├── ex01_basics.jl             # TODO穴埋め形式の問題
│   ├── ex03_mle.jl
│   ├── ex06_numerics.jl
│   └── solutions/                 # 解答（@test で自己採点できる）
│       ├── ex01_basics.jl
│       ├── ex03_mle.jl
│       └── ex06_numerics.jl
│
└── MiniProject/                   # lint/format/test が動く小さな独立パッケージ
    ├── README.md
    ├── Project.toml               # 独自の依存・compat（ルートとは別環境）
    ├── Manifest.toml
    ├── src/
    │   └── MiniProject.jl         # 例：簡単な統計/数値ユーティリティ
    └── test/
        └── runtests.jl            # @testset。`pkg> test` で実行
```

---

## 環境の二層構造

このリポジトリは**2つの独立したJulia環境**を持つ。混在させない。

### 1. ルート環境（学習コンテンツ実行用）

- 場所: リポジトリ直下の `Project.toml` / `Manifest.toml`
- 用途: `notebooks/`・`scripts/`・`exercises/` の実行
- 内容: 学習で使う全パッケージ（Distributions, Turing, GLM, DifferentialEquations, Plots/Makie, Flux など）を集約
- 起動: `julia --project=.`

```toml
# Project.toml（ルート・抜粋）
name = "JuliaLearning"
[deps]
Distributions = "31c24e10-..."
Turing        = "fce5fe82-..."
GLM           = "38e38edf-..."
DifferentialEquations = "0c46a032-..."
Plots         = "91a5bcdd-..."
# ... 章で使うものを列挙

[compat]
julia = "1.10"
```

> 学習用なので依存は「全部入り」で良い。重さが気になれば章グループ別に環境を分けることも可能だが、初学では単一環境が迷いにくい。

### 2. MiniProject 環境（開発作法の練習用）

- 場所: `MiniProject/Project.toml`（独立）
- 用途: lint・format・test・パッケージ構造の練習
- 起動: `cd MiniProject && julia --project=.`
- ルート環境とは完全に分離（依存が混ざらない）

この二層により、「学習コンテンツの重い依存」と「クリーンなパッケージ開発練習」を分離できる。

---

## ノートブックのワークフロー（ipynb正本 + nbstripout）

### カーネルの用意

IJulia でルート環境に紐づくカーネルを登録する。

```julia
using Pkg; Pkg.activate(".")          # ルート環境
Pkg.instantiate()                      # Manifestから復元
using IJulia
installkernel("JuliaLearning", "--project=@.")   # この環境に固定したカーネル
```

`--project=@.` 付きカーネルにより、ノートブックは常にルート環境で実行され、再現性が保たれる。

### 起動

```bash
julia --project=. -e 'using IJulia; notebook(dir="notebooks")'
# または VSCode / JupyterLab から JuliaLearning カーネルを選択
```

### 出力をコミットしない仕組み（nbstripout）

ipynbは出力セルや実行カウントが差分を汚すため、**コミット時に自動で出力を除去**する。

```bash
pip install nbstripout        # Python製の軽量ツール（pixi不要、pipxでも可）
nbstripout --install          # このリポジトリの .git に gitフィルタを登録
```

これで `git add` 時に出力が自動的にストリップされ、リポジトリにはコード＋Markdownのみが残る。手元の実行結果は保持される（作業ツリーは変わらない）。

`.gitattributes` に以下が自動追記される:

```
*.ipynb filter=nbstripout
*.ipynb diff=ipynb
```

> nbstripout は「ipynbを正本にしつつGit差分を綺麗に保つ」最小構成。Jupytextのような二重管理が不要で、要件（ipynb正本）に最も素直。

### pre-commit による自動化（任意）

チェックを commit 時に強制したい場合:

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/kynan/nbstripout
    rev: 0.7.1
    hooks:
      - id: nbstripout
```

```bash
pip install pre-commit && pre-commit install
```

---

## 各章のノートブックとドキュメントの対応

ドキュメント（`docs/`）は「読んで理解する」読み物、ノートブック（`notebooks/`）は「動かして確かめる」教材。1対1で対応させる。

| 章 | docs | notebook | scripts |
|----|------|----------|---------|
| 00 環境構築 | ✓ | （手順書のため不要） | — |
| 01 基本文法 | ✓ | ✓ | — |
| 02 Juliaらしさ | ✓ | ✓（@btimeで計測体験） | — |
| 03 MLE | ✓ | ✓ | — |
| 04 ベイズ | ✓ | ✓（MCMC/ADVI実行） | — |
| 05 GLM/GAM | ✓ | ✓ | — |
| 06 数値解析 | ✓ | ✓ | heat/wave の .jl |
| 07 シミュレーション | ✓ | ✓ | gillespie/MC の .jl |
| 08 機械学習 | ✓ | ✓ | — |
| 09 可視化 | ✓ | ✓（各ライブラリ描画） | — |
| 10 連携 | ✓ | （環境依存のため scripts へ） | call_c.jl / call_python.jl |

**判断基準**:
- ノートブック向き = 出力（図・表・分布）をその場で見たい、対話的に試す章
- スクリプト向き = 並列実行・時間計測・ビルドを伴う・端末で回す例（07の並列MC、06のPDE時間発展、10の連携）

---

## scripts の実行モデル

各 `.jl` はルート環境で単体実行できる。冒頭に環境固定の定型を置く。

```julia
# scripts/06_heat_equation.jl の先頭
using Pkg
Pkg.activate(dirname(@__DIR__))   # リポジトリルートの環境を有効化
# 以降、docsの06章のコードをそのまま実行可能な形で
```

実行:

```bash
julia --project=. scripts/06_heat_equation.jl
julia --project=. -t auto scripts/07_monte_carlo_threads.jl   # スレッド並列
```

### 連携サンプル（pixiなしで動く）

```bash
# C連携：system gcc でビルドしてから ccall
bash scripts/interop/c/build.sh         # gcc -shared -fPIC add.c -o libadd.so
julia --project=. scripts/interop/call_c.jl

# Python連携：CondaPkg が初回に専用Python環境を自動構築
julia --project=. scripts/interop/call_python.jl
```

---

## 演習（exercises）の仕組み

問題ファイルは TODO/穴埋め形式。解答は `solutions/` に分離し、`@test` で自己採点できる構造にする。

```julia
# exercises/ex01_basics.jl（問題）
# TODO: 1から n までの二乗和を返す関数を実装せよ
function sum_of_squares(n)
    # ここを実装
    error("not implemented")
end

# 自己チェック（解けたらコメントを外す）
# using Test
# @test sum_of_squares(3) == 14
```

```julia
# exercises/solutions/ex01_basics.jl（解答）
sum_of_squares(n) = sum(i^2 for i in 1:n)

using Test
@testset "ex01" begin
    @test sum_of_squares(3) == 14
    @test sum_of_squares(0) == 0
end
```

解答の検証:

```bash
julia --project=. exercises/solutions/ex01_basics.jl
```

---

## MiniProject の仕組み（lint / format / test）

開発作法を練習する独立パッケージ。Pkg と標準ツールだけで lint・format・test が動く。

### 構成

```julia
# MiniProject/src/MiniProject.jl
module MiniProject

export running_mean, welford_var

"""移動平均（学習用の小さな実装例）"""
running_mean(x) = cumsum(x) ./ (1:length(x))

"""Welfordの逐次分散"""
function welford_var(x)
    n = 0; mean = 0.0; M2 = 0.0
    for xi in x
        n += 1
        d = xi - mean
        mean += d / n
        M2 += d * (xi - mean)
    end
    return n < 2 ? NaN : M2 / (n - 1)
end

end
```

```julia
# MiniProject/test/runtests.jl
using Test, MiniProject, Statistics

@testset "MiniProject" begin
    @test running_mean([1,2,3])[end] == 2.0
    @test welford_var([1.0,2.0,3.0,4.0]) ≈ var([1.0,2.0,3.0,4.0])
end
```

### 各タスクの実行（pixiなし・全てPkg/標準）

```bash
cd MiniProject

# テスト（cargo test 相当）
julia --project=. -e 'using Pkg; Pkg.test()'

# フォーマット（rustfmt 相当）
julia --project=. -e 'using JuliaFormatter; format(".")'

# 静的解析・lint（clippy 相当）
julia --project=. -e 'using JET; report_package("MiniProject")'

# パッケージ品質検査
julia --project=. -e 'using Aqua, MiniProject; Aqua.test_all(MiniProject)'
```

> JuliaFormatter / JET / Aqua は「共有開発環境」に入れておき、プロジェクト依存を汚さないのが定石（docs/00章参照）。MiniProjectの `[extras]`+`[targets]` にテスト専用依存として入れる方法もある。

---

## タスク入口（Makefile・任意）

毎回の長いコマンドを短縮するため、薄いMakefileを置く（make があれば便利、なくても上記コマンドで代替可）。

```makefile
# Makefile
JULIA := julia --project=.

.PHONY: setup nb fmt test strip mini-test mini-fmt

setup:          ## 依存を復元しカーネル登録
	$(JULIA) -e 'using Pkg; Pkg.instantiate(); using IJulia; installkernel("JuliaLearning", "--project=@.")'

nb:             ## ノートブック起動
	$(JULIA) -e 'using IJulia; notebook(dir="notebooks")'

fmt:            ## リポジトリ全体を整形
	$(JULIA) -e 'using JuliaFormatter; format(["scripts","exercises","MiniProject"])'

strip:          ## 全ノートブックの出力を除去
	nbstripout notebooks/*.ipynb

mini-test:      ## MiniProjectのテスト
	cd MiniProject && julia --project=. -e 'using Pkg; Pkg.test()'

mini-fmt:       ## MiniProjectを整形
	cd MiniProject && julia --project=. -e 'using JuliaFormatter; format(".")'
```

---

## .gitignore の要点

```gitignore
# Julia
*.jl.cov
*.jl.mem
/docs/build/

# ノートブックのチェックポイント
.ipynb_checkpoints/

# CondaPkg が作るPython環境（連携サンプル用・再生成可能）
.CondaPkg/

# C連携のビルド生成物
scripts/interop/c/*.so
scripts/interop/c/*.dylib
scripts/interop/c/*.dll

# エディタ
.vscode/        # 共有したい設定だけは個別に許可
```

> `Manifest.toml` は**コミットする**（学習リポジトリの再現性のため）。`.CondaPkg/` とCビルド生成物は再生成可能なので無視。

---

## セットアップ手順（README に載せる想定）

```bash
# 1. Julia本体（未導入なら）
curl -fsSL https://install.julialang.org | sh
juliaup add lts && juliaup default lts

# 2. リポジトリ取得
git clone <repo-url> julia-learning && cd julia-learning

# 3. 依存復元＋ノートブックカーネル登録
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. -e 'using IJulia; installkernel("JuliaLearning", "--project=@.")'

# 4. （任意）出力除去フィルタ
pip install nbstripout && nbstripout --install

# 5. 学習開始
julia --project=. -e 'using IJulia; notebook(dir="notebooks")'
#   または VSCode で notebooks/01_basics.ipynb を開き JuliaLearning カーネルを選択
```

---

## 拡張余地（将来）

- **docsをWebサイト化**: `Documenter.jl` で `docs/` をHTML化し、`jldoctest` でコード例をテスト化（CI不要なら手元 `make docs` で生成）
- **章別環境への分割**: 依存が重くなれば `notebooks/heavy/Project.toml` のように章グループ別環境に分離
- **Binder/Codespaces対応**: `Manifest.toml` があるのでクラウド実行環境への載せ替えは容易
- **MiniProjectの拡充**: 学習が進んだら、07章のモンテカルロ基盤を題材に「依存注入・型安定・ベンチマーク」を実践する中規模プロジェクトへ発展

---

## まとめ

- **pixi不要**: juliaup + Pkg で環境・依存・ロックが完結。C連携は system gcc、Python連携は CondaPkg が自動管理
- **ipynb正本 + nbstripout**: 編集体験を保ちつつGit差分を綺麗に保つ最小構成
- **二層環境**: 学習コンテンツ用のルート環境と、開発作法練習用の独立MiniProject環境を分離
- **同居可能**: 小プロジェクトは別リポにせず同居でき、独立した lint/format/test が動く
- **CIなし**: Makefileの薄いタスクでローカル実行を簡便化
```
