# 02. Juliaらしいコーディング

Juliaを「速くて拡張しやすい」言語たらしめている核心は**多重ディスパッチ**と**型安定性**です。本章はその設計哲学と実践を扱います。

## 2.1 多重ディスパッチ — 設計の中心

OOPのメソッドは「第一引数（レシーバ）」の型だけで呼び先が決まります。Juliaは**全引数の型の組み合わせ**で関数を選びます。これがJuliaの設計思想の中心です。

```julia
# 同名 collide に、引数型の組み合わせごとにメソッドを定義
abstract type Shape end
struct Circle <: Shape; r::Float64; end
struct Rect   <: Shape; w::Float64; h::Float64; end

collide(a::Circle, b::Circle) = "円と円"
collide(a::Circle, b::Rect)   = "円と矩形"
collide(a::Rect,   b::Rect)   = "矩形と矩形"
collide(a::Shape,  b::Shape)  = "一般のフォールバック"

collide(Circle(1), Rect(2, 3))   # "円と矩形"
```

### なぜ強力か：拡張の方向が自由

OOPでは「新しい型を足す」のは容易だが「既存型に新しい操作を足す」のは難しい（式の問題＝Expression Problem）。多重ディスパッチでは**型も操作も後から自由に追加**できます。

```julia
# 他人のパッケージの型 Circle に、自分の新しい操作 describe を後付けできる
describe(c::Circle) = "半径 $(c.r) の円"
```

このため、Juliaのエコシステムは**疎結合な部品が自然に組み合わさる**特性があります（例：任意の数値型 × 任意の微分方程式ソルバ × 任意の自動微分が、各々を知らなくても合成できる）。

### インターフェースは「ダックタイピング＋約束」

Juliaに `interface` キーワードはありません。慣習として「この関数群を実装すれば、この抽象型として振る舞える」という約束（インターフェース）を文書で定めます。代表例が反復子（iteration）インターフェース:

```julia
struct Countdown
    from::Int
end

# iterate を2メソッド実装すれば for で回せる
Base.iterate(c::Countdown) = (c.from, c.from)
function Base.iterate(c::Countdown, state)
    state <= 1 && return nothing
    return (state - 1, state - 1)
end

for x in Countdown(3)
    print(x, " ")   # 3 2 1
end
```

既存の総称関数（`Base.iterate`, `Base.length`, `Base.show` など）に**自分の型用のメソッドを追加**するのが、Juliaでの「インターフェース実装」です。

## 2.2 型安定性 — 速さの鍵

Juliaが速いのは、関数を**引数の具象型ごとにネイティブコードへJITコンパイル**するからです。その前提は**型安定（type-stable）**であること：すなわち、入力の型が決まれば出力の型が決まること。

### 型不安定の例と検出

```julia
# 悪い例：xの符号で返る型が変わりうる構造
function bad(x)
    if x > 0
        return x        # Int なら Int
    else
        return 0.0      # ここだけ Float64 → 返り値が Union{Int,Float64}
    end
end
```

`@code_warntype` で診断します（赤く表示される `Union`/`Any` が危険信号）:

```julia
@code_warntype bad(1)
```

`JET.@report_opt bad(1)` でも動的ディスパッチや不安定箇所を検出できます。

### 型安定に直すイディオム

```julia
# 良い例：返り値の型を揃える
function good(x::T) where {T<:Real}
    return x > 0 ? x : zero(T)   # zero(T) で同じ型のゼロを得る
end
```

`zero(T)`, `one(T)`, `oneunit(T)`, `eltype(x)`, `similar(x)` といった**型を保つ補助関数**を使うのが定石です。

### 性能の落とし穴：型不安定なグローバル変数

グローバル変数は型が変わりうるため、それを直接使う関数は型不安定になりがち。**処理は関数に閉じ込める**のが鉄則です。

```julia
# 悪い：グローバルをループで参照
x = 0
for i in 1:10^7; global x += i; end   # 遅い

# 良い：関数化
function f()
    x = 0
    for i in 1:10^7; x += i; end
    return x
end
f()   # 速い
```

定数なら `const` を付けると型が固定され最適化されます:

```julia
const SPEED_OF_LIGHT = 299_792_458
```

## 2.3 メモリと配列の作法

### in-placeとアロケーション削減

ホットループでは新規配列確保を避けます。`!` 版や `@.`、`@views` を活用:

```julia
# 悪い：毎回新しい配列
function step(u)
    return u .+ 0.1 .* laplacian(u)
end

# 良い：出力バッファに書き込む
function step!(out, u)
    @. out = u + 0.1 * laplacian(u)
    return out
end
```

`@views` ブロックで配列スライスをすべてビュー化（コピー回避）:

```julia
@views function process(A)
    col = A[:, 1]    # コピーされない
    # ...
end
```

`@inbounds` で境界チェックを外す（安全を確認した上で）、`@simd` でベクトル化を促す:

```julia
function dot_fast(a, b)
    s = zero(eltype(a))
    @inbounds @simd for i in eachindex(a, b)
        s += a[i] * b[i]
    end
    return s
end
```

> `eachindex(a, b)` は両配列で安全な添字範囲を返し、1始まり問題やサイズ不一致を避けるイディオム。

### 列優先を意識したループ順

Juliaは列優先。最内ループは**第一インデックス（行）**を回すとキャッシュ効率が良い:

```julia
# 良い：内側で行（第一次元）を回す
for j in axes(A, 2)        # 列
    for i in axes(A, 1)    # 行（最内）
        A[i, j] = ...
    end
end
```

## 2.4 関数型スタイルと高階関数

```julia
map(x -> x^2, 1:5)
filter(iseven, 1:10)
reduce(+, 1:100)
foldl(*, 1:5)               # 左畳み込み
mapreduce(x -> x^2, +, 1:5) # mapとreduceの融合

# do構文（最後の引数が関数のときの糖衣。Rubyのブロックに近い）
open("data.txt") do io
    for line in eachline(io)
        println(line)
    end
end   # 自動でclose
```

### パイプとコンポジション

```julia
1:10 |> sum |> sqrt          # パイプ
(sqrt ∘ sum)(1:10)            # 合成（\circ<TAB>）
filter(iseven, 1:10) .|> string   # ブロードキャストパイプ
```

## 2.5 ディスパッチで分岐を消す設計

`if isa(...)` の連鎖は、メソッド分割に置き換えるのがJulia流（速く・拡張しやすい）。

```julia
# Anti-pattern
function process(x)
    if x isa Int
        ...
    elseif x isa String
        ...
    end
end

# Julia-idiomatic
process(x::Int)    = ...
process(x::String) = ...
```

### Holy Traits（トレイト的設計）

型階層に縛られず「ある能力を持つか」で分岐したいときの定石パターン。型をタグに写してディスパッチします。

```julia
abstract type SamplingStyle end
struct IID <: SamplingStyle end
struct Correlated <: SamplingStyle end

samplingstyle(::Type{<:MyGaussian}) = IID()
samplingstyle(::Type{<:MyMarkov})   = Correlated()

estimate(x) = estimate(samplingstyle(typeof(x)), x)
estimate(::IID, x)        = "独立同分布として推定"
estimate(::Correlated, x) = "相関を考慮して推定"
```

## 2.6 パフォーマンス計測のイディオム

```julia
@time f()                 # 簡易（コンパイル時間込みなので2回目を見る）

using BenchmarkTools
@btime f($x)              # 統計的に正確。$ で変数を補間し計測ノイズを除去
@benchmark f($x)          # 詳細分布

# プロファイラ
using Profile
@profile f()
Profile.print()
# 可視化は ProfileView.jl / PProf.jl
```

`@btime` で **0 allocations** を目指すのが数値ホットループの目標です。

## 2.7 「最初のプロットが遅い」問題（TTFX）

Juliaは初回実行時にJITコンパイルが走るため、最初の呼び出しが遅い（Time To First X）。対策:

- 開発中はREPL/Reviseを起動しっぱなしにしてコンパイル結果を再利用
- Julia 1.9以降の**ネイティブコードキャッシュ**で大幅改善済み
- 配布時は `PackageCompiler.jl` でsysimageや実行ファイルを作成

## 2.8 ドキュメンテーションと表示のカスタム

```julia
"""
    area(r)

半径 `r` の円の面積を返す。

# Examples
```jldoctest
julia> area(1)
3.141592653589793
```
"""
area(r) = π * r^2

# 自前型の表示をカスタム（Base.show を拡張）
struct Money; yen::Int; end
Base.show(io::IO, m::Money) = print(io, "¥", m.yen)
```

`jldoctest` ブロックは Documenter.jl でテストも兼ねます（Pythonのdoctest相当）。

---

**まとめ**: ①操作は多重ディスパッチで分割し `if isa` を避ける、②型安定を `@code_warntype`/JETで保つ、③ホットループはin-place・`@views`・`@inbounds`・列優先、④`@btime` でアロケーションを潰す。この4点がJuliaらしさと速さの土台です。
