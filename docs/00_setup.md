# 00. 開発環境の管理とセットアップ

Pythonでいうところのpyenv+uv、Rustでいうcargo+rustupに相当する仕組みが、Juliaにも統合された形で存在します。本章ではそれらの対応関係を軸に整理します。

## 0.1 ツールの対応表

| 目的 | Python | Rust | Julia |
|------|--------|------|-------|
| バージョン管理 | pyenv / uv python | rustup | **juliaup** |
| プロジェクト/依存管理 | uv / poetry | cargo | **Pkg**（標準ライブラリ） |
| ロックファイル | uv.lock | Cargo.lock | **Manifest.toml** |
| マニフェスト | pyproject.toml | Cargo.toml | **Project.toml** |
| フォーマッタ | ruff format / black | rustfmt | **JuliaFormatter.jl** |
| リンタ | ruff / flake8 | clippy | **JET.jl** / Aqua.jl |
| LSP | pyright / pylsp | rust-analyzer | **LanguageServer.jl** |
| REPL | ipython | — | **組み込みREPL**（強力） |
| デバッガ | pdb / debugpy | lldb / gdb | **Debugger.jl** / Infiltrator.jl |

最大の特徴は、**Pkgとバージョン管理がランタイムに統合**されている点です。`cargo` 相当はほぼ標準ライブラリの `Pkg` で完結し、外部ツールを足す必要が少なくなっています。

## 0.2 juliaup によるインストールとバージョン固定

`rustup` と同じ思想のクロスプラットフォーム・インストーラです。

```bash
# Linux / macOS
curl -fsSL https://install.julialang.org | sh

# 確認
juliaup --version
```

チャンネル（バージョン系列）の管理:

```bash
juliaup add lts          # 長期サポート版を追加
juliaup add 1.11         # 特定マイナーを追加
juliaup status           # インストール済みを一覧
juliaup default lts      # 既定を切替
juliaup update           # 最新へ更新
```

プロジェクト単位でJuliaバージョンを固定したい場合、リポジトリ直下に **`.julia-version` 相当の運用**として、後述の `Project.toml` の `[compat]` で `julia` バージョンを宣言します（`rust-toolchain.toml` のような厳密固定はないため、CIでバージョンを明示するのが定石）。

## 0.3 プロジェクトの作成と Pkg

Juliaの依存管理は「環境（environment）」単位です。`uv` の仮想環境やcargoのプロジェクトに相当します。

```bash
# プロジェクト雛形を作る（Pkg.generate相当）
julia -e 'using Pkg; Pkg.generate("MyProject")'
cd MyProject
```

生成物:

```
MyProject/
├── Project.toml      # 依存とメタデータ（Cargo.toml相当）
└── src/
    └── MyProject.jl  # エントリモジュール
```

REPLには **Pkgモード**があり、`]` キーで入ります。`cargo add` などに直感的に対応します。

```julia-repl
julia> ]                       # Pkgモードへ
(MyProject) pkg> activate .     # この環境を有効化（uv環境のactivate相当）
(MyProject) pkg> add DataFrames CSV   # 依存追加（cargo add 相当）
(MyProject) pkg> status               # 一覧
(MyProject) pkg> rm CSV               # 削除
(MyProject) pkg> update               # 更新
(MyProject) pkg> instantiate          # Manifestから復元（uv sync 相当）
(MyProject) pkg> test                 # テスト実行（cargo test 相当）
```

スクリプトからの等価操作:

```julia
using Pkg
Pkg.activate(".")
Pkg.add(["DataFrames", "CSV"])
Pkg.instantiate()
```

### Project.toml と Manifest.toml

- **Project.toml**: 直接依存と互換性制約（`Cargo.toml` / `pyproject.toml` に対応）
- **Manifest.toml**: 推移的依存まで含めた完全な固定（`Cargo.lock` / `uv.lock` に対応）

`Manifest.toml` はコミットすることで**完全な再現性**が得られます（アプリは必ずコミット、ライブラリは通常コミットしない、という運用はPython/Rustと同じ）。

```toml
# Project.toml の例
name = "MyProject"
uuid = "..."
version = "0.1.0"

[deps]
DataFrames = "a93c6f00-e57d-5684-b7b6-d8193f3e46c0"

[compat]
DataFrames = "1"
julia = "1.10"
```

### 環境の切替（重要なTIPS）

`JULIA_PROJECT` 環境変数、または起動時 `--project` で環境を指定できます。

```bash
julia --project=.          # カレントのProject.tomlを使う
JULIA_PROJECT=@. julia     # 親方向に最も近いProject.tomlを探索
```

開発ツール（フォーマッタ等）は「グローバル共有環境」に入れ、プロジェクト依存を汚さないのが定石です。

```julia-repl
pkg> activate @mystack     # 共有環境（~/.julia/environments/mystack）
pkg> add JuliaFormatter Revise JET
```

## 0.4 Revise.jl — 編集即反映の必須ツール

`uvicorn --reload` やcargo-watchに近い体験を、REPLを生かしたまま実現します。これがJulia開発生産性の核です。

```julia
using Revise        # 最初にこれを読む
using MyProject      # 以後、src配下を編集すると自動で再ロードされる
```

`~/.julia/config/startup.jl` に書いておくと毎回自動で有効になります:

```julia
# ~/.julia/config/startup.jl
try
    using Revise
catch e
    @warn "Revise not loaded" exception=e
end
```

## 0.5 フォーマッタ・リント・静的解析

### JuliaFormatter.jl（rustfmt / ruff format 相当）

```julia
using JuliaFormatter
format(".")                       # ディレクトリを再帰整形
format("src", style=BlueStyle())  # スタイル指定
```

`.JuliaFormatter.toml` で設定を固定:

```toml
style = "blue"
margin = 92
indent = 4
```

### JET.jl（型レベル静的解析 / clippy + pyright に近い）

実行せずに型不整合・到達不能・潜在エラーを検出します。

```julia
using JET
report_package("MyProject")    # パッケージ全体を解析
@report_call myfunc(1, 2.0)    # 特定呼び出しの型推論を解析
@report_opt myfunc(1, 2.0)     # 動的ディスパッチ等の最適化阻害を検出
```

### Aqua.jl（パッケージ品質の自動検査）

未定義export、メソッドの曖昧性、未宣言依存、型海賊（type piracy）などをCIで自動チェック。ライブラリ開発では事実上の標準です。

```julia
using Aqua, MyProject
Aqua.test_all(MyProject)
```

## 0.6 テスト（cargo test / pytest 相当）

標準ライブラリ `Test` を使います。`test/runtests.jl` が慣例の入口です。

```julia
# test/runtests.jl
using Test, MyProject

@testset "算術" begin
    @test add(2, 3) == 5
    @test_throws DomainError mysqrt(-1)
    @testset "ベクトル" begin
        @test sum([1,2,3]) == 6
    end
end
```

```julia-repl
pkg> test     # test/runtests.jl を専用環境で実行
```

## 0.7 REPL・Jupyter・notebook

### 組み込みREPLのモード

| キー | モード | 用途 |
|------|--------|------|
| （通常） | Julian | コード実行 |
| `]` | Pkg | パッケージ操作 |
| `?` | Help | ドキュメント表示 |
| `;` | Shell | シェルコマンド |
| `Backspace`（行頭） | 戻る | 通常モードへ |

`OhMyREPL.jl` を入れると構文ハイライトと括弧マッチが付きます。

### Jupyter

```julia-repl
pkg> add IJulia
julia> using IJulia; notebook()   # Jupyterを起動（未導入なら自動でminicondaを案内）
```

VSCodeのnotebookやJupyterLabからJuliaカーネルとして利用可能です。

### Pluto.jl（リアクティブnotebook）

セル間の依存を自動追跡し、変更すると依存セルが再計算される独自notebook。状態の不整合が起きにくく、教材・探索的解析に向きます。

```julia-repl
pkg> add Pluto
julia> using Pluto; Pluto.run()
```

## 0.8 エディタ設定

### VSCode

公式 **Julia拡張**（julialang.language-julia）が標準。内部でLanguageServer.jlを使い、補完・定義ジャンプ・インライン結果表示・統合REPL・プロット表示・デバッガを提供します。

主な機能:
- `Julia: Start REPL`（統合REPL。Reviseが効く）
- インライン評価（`Alt+Enter` で行・ブロック実行）
- ワークスペースの変数インスペクタ
- 組み込みデバッガ（後述）

### Zed

Zedは `language-julia` 拡張を入れると、LanguageServer.jl 経由でLSP機能（補完・診断・定義ジャンプ）が動きます。フォーマット連携はJuliaFormatterを外部コマンドとして設定します。VSCodeほど統合REPL周りは作り込まれていないため、REPLは別端末で `julia --project` を併用するのが現実的です。

### LSPの起動が遅い問題

LanguageServer.jlは初回にプロジェクト全体を解析するため起動が重いことがあります。共有環境にプリコンパイル済みで置く、`JULIA_NUM_THREADS` を設定する等で緩和します。

## 0.9 デバッガ

### Debugger.jl（pdb / lldb 相当）

```julia
using Debugger
@enter myfunc(1, 2)    # ステップ実行を開始
```

`n`（次行）、`s`（ステップイン）、`c`（継続）、`bt`（バックトレース）など、gdb風のコマンド。ただしインタプリタ実行のため**低速**です。

### Infiltrator.jl（実用上の主力）

ブレークポイントを埋め込み、その地点のローカル変数をREPLで触れます。フル実行速度を保ったまま「気になる箇所だけ覗く」用途に最適で、実務ではこちらが多用されます。

```julia
using Infiltrator

function f(x)
    y = x^2
    @infiltrate          # ここで停止しREPLが開く（@infiltrate condition で条件付きも可）
    return y + 1
end
```

REPL内で `@locals` を見たり、変数を評価したりして `@continue` で再開します。

### VSCode統合デバッガ

ブレークポイントをGUIで設定し、変数ウォッチ・コールスタック表示が可能。「compiled mode」を併用すると、注目しない関数はネイティブ実行して高速化できます。

## 0.10 CI（GitHub Actions）の最小例

```yaml
# .github/workflows/CI.yml
name: CI
on: [push, pull_request]
jobs:
  test:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        version: ['1.10', '1.11', 'nightly']
    steps:
      - uses: actions/checkout@v4
      - uses: julia-actions/setup-julia@v2
        with:
          version: ${{ matrix.version }}
      - uses: julia-actions/cache@v2
      - uses: julia-actions/julia-buildpkg@v1
      - uses: julia-actions/julia-runtest@v1
```

`julia-actions` 群は Pythonの `setup-uv`、Rustの `actions-rs` に相当する公式アクション群です。

---

**まとめ**: juliaup（=rustup）＋ Pkg（=cargo）が中核。Revise.jlで編集即反映、JuliaFormatter/JET/Aquaで品質担保、Infiltratorで実用デバッグ。Python/Rustのワークフローの「型」がほぼそのまま移植できます。
