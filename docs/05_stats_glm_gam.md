# 05. 統計③ 一般化線形モデル（GLM）と一般化加法モデル（GAM）

頻度論的なGLMは `GLM.jl`、平滑化項を含むGAMは `GAM.jl` あるいはベイズ的な定式化（Turing + 基底展開）で扱います。

## 5.1 パッケージ

| パッケージ | 役割 | R対応 |
|-----------|------|-------|
| GLM.jl | 線形回帰・GLM（ロジスティック/ポアソン等） | stats::glm |
| StatsModels.jl | `@formula` によるモデル式・計画行列 | formula |
| MixedModels.jl | 線形・一般化線形混合モデル | lme4 |
| GAM.jl | 一般化加法モデル（平滑化スプライン） | mgcv |
| DataFrames.jl | データフレーム | data.frame |

```julia-repl
pkg> add GLM StatsModels DataFrames Distributions Random
```

## 5.2 線形回帰（`@formula`）

RやstatsmodelsのようなformulaインターフェースをStatsModels.jlが提供します。

```julia
using GLM, DataFrames, Random
Random.seed!(1)

n = 200
df = DataFrame(
    x1 = randn(n),
    x2 = randn(n),
)
df.y = 1.0 .+ 2.0 .* df.x1 .- 1.5 .* df.x2 .+ 0.5 .* randn(n)

# 線形モデル
ols = lm(@formula(y ~ x1 + x2), df)
display(ols)

coef(ols)           # 係数
stderror(ols)       # 標準誤差
confint(ols)        # 信頼区間
r2(ols)             # 決定係数
predict(ols)        # 予測値
residuals(ols)      # 残差
```

formulaは交互作用・多項式・関数変換も書けます:

```julia
lm(@formula(y ~ x1 * x2), df)          # 主効果＋交互作用
lm(@formula(y ~ x1 + x1^2), df)        # 二次項
lm(@formula(y ~ log(abs(x1) + 1)), df) # 関数変換
```

## 5.3 ロジスティック回帰（二項GLM）

```julia
using GLM, DataFrames, Distributions, Random
Random.seed!(3)

n = 500
x = randn(n)
p = 1 ./ (1 .+ exp.(-(0.5 .+ 1.2 .* x)))   # 真のロジスティック
y = rand.(Bernoulli.(p))
df = DataFrame(x = x, y = Int.(y))

logit = glm(@formula(y ~ x), df, Binomial(), LogitLink())
display(logit)

# オッズ比
exp.(coef(logit))

# 新規データへの予測（確率スケール）
newdf = DataFrame(x = [-1.0, 0.0, 1.0])
predict(logit, newdf)
```

## 5.4 ポアソン回帰（計数データ）

```julia
using GLM, DataFrames, Distributions, Random
Random.seed!(5)

n = 400
x = randn(n)
λ = exp.(0.3 .+ 0.8 .* x)
y = rand.(Poisson.(λ))
df = DataFrame(x = x, y = y)

pois = glm(@formula(y ~ x), df, Poisson(), LogLink())
display(pois)
```

### 過分散への対処

ポアソンで過分散が疑われる場合は負の二項回帰:

```julia
negbin = negbin(@formula(y ~ x), df, LogLink())   # GLM.jl の負の二項
```

## 5.5 リンク関数と分布族の対応

| 目的 | 分布族 | 既定リンク |
|------|--------|-----------|
| 連続・正規誤差 | `Normal()` | `IdentityLink()` |
| 二値・割合 | `Binomial()` | `LogitLink()` |
| 計数 | `Poisson()` | `LogLink()` |
| 正の連続・分散∝平均² | `Gamma()` | `InverseLink()` |
| 過分散計数 | 負の二項 | `LogLink()` |

```julia
glm(@formula(y ~ x), df, Gamma(), LogLink())   # リンクは明示指定も可
```

## 5.6 一般化線形混合モデル（GLMM）

`MixedModels.jl` はlme4と同等の構文（`(1|group)` でランダム切片）。

```julia
using MixedModels, DataFrames, Random

# ランダム切片付きロジスティック
gm = fit(MixedModel,
         @formula(y ~ x + (1|group)),
         df, Binomial(), LogitLink())
display(gm)

# ランダム切片＋ランダム傾き
fit(MixedModel, @formula(y ~ x + (1 + x | group)), df)
```

線形混合モデル（連続応答）:

```julia
lmm = fit(MixedModel, @formula(y ~ x + (1|group)), df)
VarCorr(lmm)     # 分散成分
ranef(lmm)       # ランダム効果の推定
```

## 5.7 一般化加法モデル（GAM）

非線形な平滑効果 `s(x)` を扱います。Rの `mgcv` に相当するのが `GAM.jl`。

```julia
using GAM, DataFrames, Random
Random.seed!(9)

n = 300
x = sort(rand(n) .* 10)
y = sin.(x) .+ 0.3 .* randn(n)        # 非線形な真の関係
df = DataFrame(x = x, y = y)

# 平滑項 s(x) を含むGAM
model = gam(@formula(y ~ s(x)), df)
pred = predict(model)
# plot(df.x, df.y, seriestype=:scatter); plot!(df.x, pred) などで可視化
```

> `GAM.jl` は発展途上のため、API・安定性は `mgcv` ほど成熟していません。実務で堅牢さが必要なら、(a) 後述のベイズGAM、(b) RCall.jl 経由で `mgcv` を呼ぶ（第10章参照）、のいずれかが堅実です。

## 5.8 ベイズGAM（基底展開 + Turing）

平滑関数をスプライン基底（あるいは多項式・フーリエ基底）で展開し、係数に縮小事前（罰則に相当）を置くと、Turingで柔軟にGAMを構成できます。これは定式化が透明で、不確実性も自然に得られる強力な方法です。

```julia
using Turing, Random, LinearAlgebra
Random.seed!(11)

n = 200
x = sort(rand(n))
ytrue = sin.(2π .* x)
y = ytrue .+ 0.2 .* randn(n)

# 立方Bスプライン基底を簡易に：放射基底（RBF）で代用した平滑展開
function rbf_basis(x, centers; ℓ=0.1)
    [exp(-((xi - c)^2) / (2ℓ^2)) for xi in x, c in centers]
end
centers = range(0, 1; length=15)
B = rbf_basis(x, centers)              # n × K 計画行列

@model function bayes_gam(B, y)
    K = size(B, 2)
    σ  ~ truncated(Normal(0, 1); lower=0)
    λ  ~ truncated(Normal(0, 1); lower=0)   # 平滑度（係数の縮小強度）
    β  ~ MvNormal(zeros(K), λ^2 * I)         # 縮小事前 = 罰則
    α  ~ Normal(0, 5)
    μ = α .+ B * β
    y .~ Normal.(μ, σ)
end

chain = sample(bayes_gam(B, y), NUTS(), 1000)

# 事後平均で平滑曲線を再構成
using Statistics
α̂ = mean(chain[:α])
β̂ = [mean(chain[Symbol("β[$k]")]) for k in 1:size(B,2)]
fitted = α̂ .+ B * β̂
# plot(x, y, seriestype=:scatter); plot!(x, fitted)
```

> 係数 `β` への正規事前は二次罰則（リッジ）に対応し、`λ` が平滑度を制御します。差分罰則（P-spline）にしたいなら、隣接係数の差にペナルティを置く事前（ランダムウォーク事前）を使います。

---

**まとめ**: 頻度論GLMは `GLM.jl` ＋ `@formula` でRそっくりに書ける。混合モデルは `MixedModels.jl`（lme4互換構文）。GAMは `GAM.jl` がまだ発展途上のため、堅牢さ重視なら RCall経由のmgcv、柔軟さ・不確実性評価重視ならTuringで基底展開＋縮小事前、という使い分けが現実的です。
