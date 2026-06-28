# 01. 基本文法

すでに他言語を知っている前提で、**Juliaならではの差分**を中心に最短で文法を概観します。

## 1.1 値・型・変数

動的型付けですが、型注釈を付けられます（任意・省略可）。型は実行時の最適化に使われます。

```julia
x = 42                # Int64
y = 3.14              # Float64
name = "Julia"        # String（ダブルクオート。シングルは Char）
c = 'a'               # Char
flag = true           # Bool
z = 1 + 2im           # Complex{Int64}
r = 3 // 4            # Rational（有理数）
big = 2^100           # 自動でBigInt？ → いいえ。オーバーフローに注意（後述）
```

### 数値型と任意精度

整数のオーバーフローは**ラップアラウンド**します（C/Rust同様）。任意精度が必要なら明示的に `big`:

```julia
2^63           # オーバーフローして負になる
big(2)^100     # 任意精度。BigInt
big"3.14159"   # BigFloat
```

Unicode変数名・演算子が使えます（数式に近い記述が可能）:

```julia
α = 0.05
σ² = 1.5      # 下付きはタブ補完 \sigma<TAB>\^2<TAB>
∑ = sum
```

## 1.2 関数

```julia
# 通常定義
function add(a, b)
    return a + b      # returnは省略可（最後の式が返る）
end

# 短縮形（数学的定義に便利）
square(x) = x^2

# 匿名関数
f = x -> x + 1
g = (x, y) -> x * y
```

### 型注釈・ディスパッチの基礎

引数に型を付けると、その型に対する**メソッド**を定義することになります（後述の多重ディスパッチ）。

```julia
area(r::Real) = π * r^2          # 円
area(w::Real, h::Real) = w * h   # 長方形
```

### 多値返却・オプショナル引数・キーワード引数

```julia
function divmod2(a, b)
    return a ÷ b, a % b   # タプルで多値返却
end
q, r = divmod2(17, 5)

# 位置のデフォルト引数
greet(name, greeting="Hello") = "$greeting, $name"

# キーワード引数（; の後ろ）
function plot_line(x, y; color="blue", width=1)
    # ...
end
plot_line(xs, ys; color="red")
```

### 可変長引数

```julia
sumall(xs...) = reduce(+, xs)   # xs はタプル
sumall(1, 2, 3, 4)              # => 10

# スプラット（展開）
v = [1, 2, 3]
sumall(v...)
```

### `!` の慣習

破壊的（引数を変更する）関数は名前末尾に `!` を付けます（Rの慣習に近い、Rustの `&mut` を名前で表現する文化）。

```julia
push!(arr, 4)     # arr を変更
sort!(arr)        # in-place ソート
sort(arr)         # 非破壊（コピーを返す）
```

## 1.3 制御構文

```julia
# if（値も返せる）
label = if x > 0
    "positive"
elseif x < 0
    "negative"
else
    "zero"
end

# 三項演算子
sign = x >= 0 ? "+" : "-"

# 短絡評価をガードとして使うイディオム
x > 0 && println("positive")
isvalid || error("invalid")

# while
i = 0
while i < 5
    println(i)
    i += 1
end

# for（1始まりに注意！）
for i in 1:5
    println(i)
end

for x in [10, 20, 30]
    println(x)
end

# enumerate / zip / pairs
for (i, v) in enumerate([:a, :b, :c])
    println("$i => $v")
end
for (k, v) in zip([:x, :y], [1, 2])
    println("$k=$v")
end
```

> **重要**: Juliaの配列・範囲は**1始まり**（RやFortran流）。Python/Rust/C++から来ると最初に必ず躓く点です。

## 1.4 配列とブロードキャスト

配列は第一級市民で、列優先（column-major、Fortran/R流）です。

```julia
v = [1, 2, 3]               # Vector{Int64}（1次元）
m = [1 2 3; 4 5 6]          # 2x3 Matrix（;で行区切り、空白で列）
z = zeros(3, 3)             # 3x3ゼロ行列
o = ones(Float64, 2, 2)
r = rand(3)                 # 一様乱数ベクトル
range = 1:2:10              # 1,3,5,7,9（ステップ付き範囲、遅延評価）
lin = LinRange(0, 1, 5)     # 等間隔
```

### インデクシング（1始まり、`end` で末尾）

```julia
v[1]          # 先頭
v[end]        # 末尾
v[end-1]      # 末尾の一つ前
m[2, 3]       # 行2列3
m[:, 1]       # 1列目全体
m[1, :]       # 1行目全体
v[2:3]        # スライス（コピーを返す）
@view v[2:3]  # ビュー（コピーしない。Rustのスライス参照に近い）
```

### ブロードキャスト（`.` 構文）— Juliaの強力な特徴

要素ごとの演算を、関数名や演算子に `.` を付けて表現します。NumPyの暗黙ブロードキャストを**明示的・統一的**にした仕組みです。

```julia
x = [1, 2, 3]
y = [10, 20, 30]

x .+ y           # 要素ごとの和 => [11, 22, 33]
x .^ 2           # => [1, 4, 9]
sqrt.(x)         # 任意関数を要素ごとに適用
sin.(x) .+ y     # 連鎖（融合される＝中間配列を作らない）

# @. マクロで全演算を一括ドット化
@. x^2 + 2x + 1
```

複数のドット演算は**ループ融合（loop fusion）**され、中間配列を作らず1パスで処理されます。これはNumPyに対する大きな性能上の利点です。

### 内包表記とジェネレータ

```julia
squares = [x^2 for x in 1:5]                # [1,4,9,16,25]
evens   = [x for x in 1:10 if x % 2 == 0]    # 条件付き
grid    = [(i, j) for i in 1:2, j in 1:3]    # 2x3行列の内包表記
gen     = (x^2 for x in 1:1000)              # 括弧()は遅延ジェネレータ
sum(x^2 for x in 1:100)                       # ジェネレータを直接畳み込み
```

## 1.5 型システムの骨格

### 抽象型と具象型

型は木構造を成し、**葉（具象型）だけがインスタンス化**できます。継承は型階層のみ（実装継承はない）。

```julia
abstract type Animal end
abstract type Mammal <: Animal end     # <: は「サブタイプ」

struct Dog <: Mammal
    name::String
    age::Int
end

struct Cat <: Mammal
    name::String
end

d = Dog("Pochi", 3)
d.name        # フィールドアクセス
d isa Mammal  # true
```

### 可変・不変

`struct` は既定で**不変**（Rustの値型に近く、最適化されやすい）。可変が必要なら `mutable struct`。

```julia
struct Point          # 不変
    x::Float64
    y::Float64
end

mutable struct Counter  # 可変
    n::Int
end
c = Counter(0)
c.n += 1
```

### パラメトリック型（ジェネリクス）

```julia
struct Wrapper{T}
    value::T
end

Wrapper(3)        # Wrapper{Int64}
Wrapper("hi")     # Wrapper{String}

# 型制約付き
struct Vec2{T<:Real}
    x::T
    y::T
end
```

### Union型・Nothing・Missing

```julia
maybe::Union{Int, Nothing} = nothing   # 値なしの表現（OptionalのNoneに近い）
val::Union{Float64, Missing} = missing # 欠損値（統計・DataFrames用）
```

`nothing` は「値が無い」（Rustの `None`、Pythonの `None`）、`missing` は「欠損データ」（Rの `NA`）と役割が分かれます。`missing` は演算に伝播します（`1 + missing == missing`）。

## 1.6 モジュールと名前空間

```julia
module Geometry

export area    # 公開シンボル

area(r) = π * r^2
private_helper(x) = x   # exportしなければ非公開的に扱える

end # module

using .Geometry        # export済みを取り込む
import .Geometry: area # 個別に取り込む
Geometry.private_helper(1)  # 修飾すれば外からも呼べる（厳密な隠蔽はない）
```

`using` は export済みを名前空間に展開、`import` は修飾アクセス前提で取り込む（拡張＝メソッド追加時に使う）、という使い分けです。

## 1.7 例外処理

```julia
function safe_div(a, b)
    b == 0 && throw(DivideError())
    return a / b
end

try
    safe_div(1, 0)
catch e
    if e isa DivideError
        @warn "ゼロ除算"
    else
        rethrow()
    end
finally
    println("cleanup")
end
```

## 1.8 文字列と補間

```julia
name = "Julia"
ver = 1.11
"$name $ver"                 # 補間
"$(name) version $(ver)"     # 式の補間
"""
複数行
文字列（ヒアドキュメント）
"""
join(["a", "b", "c"], ", ")  # "a, b, c"
split("a,b,c", ",")          # ["a","b","c"]
replace("hello", "l" => "L") # "heLLo"
occursin("lo", "hello")      # true
```

正規表現はリテラル `r"..."`:

```julia
m = match(r"(\d+)-(\d+)", "12-34")
m.captures   # ["12", "34"]
```

## 1.9 シンボルとメタプログラミング（さわり）

`:name` はシンボル（軽量な識別子）。マクロ（`@`で始まる）はコード変換を行います。詳細は次章以降で必要に応じて。

```julia
s = :alpha           # Symbol
@time sum(rand(1000))  # マクロ：実行時間を計測
@assert 1 + 1 == 2
@show x               # 変数名と値を表示（デバッグ用）
```

---

**まとめ**: 1始まり配列、不変structが既定、`.`ブロードキャスト、`!`の破壊的慣習、`nothing`/`missing`の役割分担が他言語との主な差分です。型注釈は任意ですが、次章の多重ディスパッチの基盤になります。
