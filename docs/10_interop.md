# 10. 他言語との比較・使い分け・連携

Juliaを既存のC++/Python/R/Rust資産とどう組み合わせるか、また「いつJuliaを選ぶか」を整理します。

## 10.1 言語の使い分け（いつJuliaを選ぶか）

| 観点 | Julia | Python | C++ | Rust | R |
|------|-------|--------|-----|------|---|
| 数値計算の速度 | ◎（ネイティブJIT） | △（要C拡張） | ◎ | ◎ | △ |
| 書きやすさ（数式直結） | ◎ | ◎ | △ | △ | ○ |
| 統計・ベイズ | ◎（Turing/SciML） | ○（PyMC/NumPyro） | △ | △ | ◎（豊富な歴史） |
| 配布・起動の速さ | △（TTFX/sysimage要） | ○ | ◎ | ◎ | ○ |
| エコシステムの広さ | ○（成長中） | ◎ | ◎ | ○ | ◎（統計特化） |
| 並列・分散 | ◎（言語に統合） | ○ | ◎ | ◎ | △ |
| メモリ安全・低レベル制御 | △ | △ | △ | ◎ | △ |

### Juliaが最も効く場面（two-language problem の解消）

「Pythonでプロトタイプ → 遅い部分をC++/Cで書き直す」という**2言語問題**を、Juliaは1言語で解決します。具体的に有利なのは:

- **分岐の多い数値シミュレーション**（状態遷移MC等）——Pythonで遅く、C++だと記述が重い領域
- **微分方程式 × 最適化 × 自動微分の合成**（SciML）——Pythonでは各々別ライブラリで接合が難しい
- **カスタム数値型を既存アルゴリズムに流し込む**（多重ディスパッチによる合成）

### Juliaが不利な場面

- 短命なCLIツール・サーバレス（起動のTTFXが効く。sysimage/PackageCompilerで緩和は可能）
- 既存Pythonエコシステム前提のチーム・本番MLサービング
- メモリ安全性が厳格に要求される低レベルシステム（Rustの領域）

> 分岐が重い状態遷移MCでPythonが遅い、というのはまさにJuliaの主戦場です。既存のPythonオーケストレーション層はそのまま、計算カーネルだけをJuliaに置き換える段階的移行も現実的です。下記の連携でPython↔Julia境界を作れます。

## 10.2 C / C++ との連携

### JuliaからCを呼ぶ（`ccall`、オーバーヘッドほぼゼロ）

Juliaは標準で共有ライブラリの関数を直接呼べます。ラッパ不要・ボイラープレートなしが特徴です。

```julia
# libc の関数を直接呼ぶ
ccall(:clock, Int32, ())                    # clock()
ccall(:sqrt, Float64, (Float64,), 2.0)      # sqrt(2.0)

# 自作の共有ライブラリ libmylib.so の関数を呼ぶ
# extern "C" double add(double a, double b) をコンパイル済みとして
result = ccall((:add, "libmylib"), Float64, (Float64, Float64), 1.0, 2.0)
```

### C++を呼ぶ

C++は名前マングリングがあるため、`extern "C"` でCインターフェースを露出してから `ccall` するのが基本。テンプレート等の高度な連携は `CxxWrap.jl`（C++側で `JLCXX_MODULE` を書く）を使います。

```cpp
// mylib.cpp — extern "C" でCインターフェースを出す
extern "C" double compute(double x) { return x * x + 1.0; }
```

```bash
g++ -shared -fPIC mylib.cpp -o libmylib.so
```

```julia
ccall((:compute, "libmylib"), Float64, (Float64,), 3.0)   # => 10.0
```

> 既存のC++ライブラリを `extern "C"` 境界で露出すれば、Juliaから直接呼べます。nanobind（Python向け）と同様の発想で、Julia向けの薄いCシムを用意する形です。

### CからJuliaを呼ぶ（組み込み）

逆に、C/C++アプリにJuliaランタイムを埋め込み、`jl_eval_string` 等でJuliaコードを実行することも可能です（`julia.h` をインクルードしリンク）。

## 10.3 Python との連携

双方向に成熟しています。

### JuliaからPythonを呼ぶ：`PythonCall.jl`（推奨）

```julia
using PythonCall

np = pyimport("numpy")
arr = np.array([1, 2, 3])
np.mean(arr)                        # Pythonのnumpyを呼ぶ

# scikit-learn を使う例
skl = pyimport("sklearn.linear_model")
model = skl.LinearRegression()
# model.fit(X, y) など
```

`PythonCall.jl` はゼロコピーに近い変換と、明示的な型変換（`pyconvert`/`Py`）で安全に相互運用します。環境は `CondaPkg.jl` でプロジェクトごとに固定でき、`uv`/pixiの思想に近い再現性が得られます。

```julia
# CondaPkg.toml で Python 依存を宣言（Manifest同様に固定）
using CondaPkg
CondaPkg.add("scipy")
```

> 旧来の `PyCall.jl` もありますが、新規は環境管理が明快な `PythonCall.jl` 系（PythonCall/CondaPkg）が推奨です。

### PythonからJuliaを呼ぶ：`juliacall`（PythonCallの対）

```python
# Python側
from juliacall import Main as jl
jl.seval("using SpecialFunctions")
jl.SpecialFunctions.gamma(5.0)          # Juliaの関数をPythonから

# Juliaの高速関数をPythonワークフローに埋め込む
jl.seval("f(x) = sum(sin, x)")
jl.f([1.0, 2.0, 3.0])
```

> これにより「PythonオーケストレーションのままJuliaの計算カーネルを呼ぶ」構成が組めます。既存のPython層からJuliaシミュレーションを呼ぶ段階的移行に有効です。

## 10.4 R との連携：`RCall.jl`

R資産（mgcv・survival・各種統計パッケージ）をそのまま使えます。第5章でGAMの堅牢な選択肢として触れた経路です。

```julia
using RCall

# Rコードを文字列マクロで実行
R"""
library(mgcv)
set.seed(1)
x <- runif(200); y <- sin(2*pi*x) + rnorm(200, 0, 0.2)
fit <- gam(y ~ s(x))
"""

# Juliaの変数をRに渡す（@rput）／Rから受け取る（@rget）
x = rand(100); y = 2 .* x .+ randn(100)
@rput x y
R"model <- lm(y ~ x)"
@rget model           # Rのオブジェクトを取得
rcopy(R"coef(model)") # R値をJulia型に変換
```

逆にRからJuliaを呼ぶには、R側パッケージ `JuliaCall`（R言語のCRANパッケージ）を使います。

## 10.5 Rust との連携

公式ラッパは未成熟ですが、**Cインターフェース（FFI）を介する**のが堅実です。Rust側で `#[no_mangle] extern "C"` を露出し、`cdylib` としてビルドして `ccall` で呼びます。

```rust
// src/lib.rs  （Cargo.toml に [lib] crate-type = ["cdylib"]）
#[no_mangle]
pub extern "C" fn rust_compute(x: f64) -> f64 {
    x.powi(2) + 1.0
}
```

```bash
cargo build --release      # target/release/libmycrate.so
```

```julia
const LIB = "target/release/libmycrate"
ccall((:rust_compute, LIB), Float64, (Float64,), 3.0)   # => 10.0
```

逆（RustからJulia）も、Juliaの埋め込みC API（`julia.h`）を `bindgen` 等でRustから叩く形になります。実験的には `jlrs` というクレートが、RustからJuliaを安全に呼ぶ／JuliaにRustをFFIする両方向の補助を提供しています。

> 配列など複雑なデータをやり取りするときは、ポインタ＋長さで渡す、あるいは Arrow フォーマットを共通の中間表現にする（`Arrow.jl` ↔ Rustの `arrow` crate）と、コピー・型不整合のリスクを抑えられます。

## 10.6 データ層での疎結合連携（言語非依存）

関数呼び出しで密結合せず、**ファイル/メモリフォーマットを共通言語**にする方法も実務では有効です。分散MC（結果をParquetに集約）などと相性が良い構成です。

| 形式 | 用途 | Julia |
|------|------|-------|
| Apache Arrow | ゼロコピー・言語横断のメモリ表現 | Arrow.jl |
| Parquet | 列指向の永続化 | Parquet2.jl |
| HDF5 | 階層的バイナリ | HDF5.jl |
| JSON/MsgPack | 軽量メッセージ | JSON3.jl / MsgPack.jl |
| ZeroMQ | プロセス間メッセージング | ZMQ.jl |

```julia
using Arrow, DataFrames
df = DataFrame(a=1:1000, b=rand(1000))
Arrow.write("data.arrow", df)          # Python(pyarrow)/Rust(arrow)/R(arrow) から読める
```

> 「Julia計算カーネルが結果をArrow/Parquetに吐き、Python/Rが集計・可視化する」という疎結合は、言語間の型・ABI問題を避けつつ各言語の強みを活かせる堅実なアーキテクチャです。ZMQ.jl を使えば、既存のZeroMQベースの分散構成にJuliaワーカーを差し込むこともできます。

## 10.7 段階的導入の現実的な戦略

1. **計算カーネルだけJulia化**：ホットな数値ループをJuliaで書き、`juliacall` でPythonから呼ぶ。オーケストレーション層はPythonのまま。
2. **データ境界で疎結合**：JuliaワーカーがArrow/Parquetを出力、既存のPython/R集計に渡す。
3. **再現性の担保**：Project.toml/Manifest.tomlをコミットし、CondaPkgでPython依存も固定。pixi/uvと同じ「ロックして再現」の規律を持ち込む。
4. **検証**：移行前後で結果が一致するか、共通の乱数シード設計（Random123のストリーム分割）で突き合わせる。

---

**まとめ**: JuliaはCを `ccall` でほぼゼロコストに呼べ、C++/Rustも `extern "C"` 境界経由で連携可能。Pythonは `PythonCall`/`juliacall` で双方向、Rは `RCall` で資産を再利用できる。密結合のFFIだけでなく、Arrow/Parquet/ZMQによる疎結合連携も有力。「分岐の重い計算カーネルだけJulia化し、Pythonオーケストレーションから呼ぶ」段階的移行が、既存資産を活かす最も現実的な道筋です。
