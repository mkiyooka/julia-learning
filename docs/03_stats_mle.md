# 03. 統計① 最尤推定によるパラメータ推定

本章では、分布のあてはめと最尤推定（MLE）をJuliaで行う方法を、`Distributions.jl` と `Optim.jl` を軸に解説します。

## 3.1 関連パッケージ

| パッケージ | 役割 | Python対応 |
|-----------|------|-----------|
| Distributions.jl | 確率分布の定義・pdf/cdf/乱数・`fit` | scipy.stats |
| Optim.jl | 汎用最適化（勾配・準ニュートン） | scipy.optimize |
| Optimization.jl | 最適化の統一フロントエンド | — |
| ForwardDiff.jl / Zygote.jl | 自動微分 | autograd / jax |
| StatsBase.jl | 記述統計・重み付き統計 | — |
| LogExpFunctions.jl | logsumexp等の数値安定関数 | scipy.special |

```julia-repl
pkg> add Distributions Optim ForwardDiff StatsBase Random
```

## 3.2 最も簡単な方法：`fit` / `fit_mle`

多くの分布は閉形式のMLEを持ち、`fit_mle` で一発です。

```julia
using Distributions, Random
Random.seed!(42)

# 真の分布からサンプル生成
true_dist = Normal(2.0, 1.5)
data = rand(true_dist, 1000)

# 最尤推定（正規分布は解析解）
est = fit_mle(Normal, data)
# Normal{Float64}(μ=2.0..., σ=1.49...)

println("推定 μ = ", est.μ, ", σ = ", est.σ)
```

他の分布も同様:

```julia
fit_mle(Exponential, rand(Exponential(3.0), 500))
fit_mle(Gamma, rand(Gamma(2.0, 1.5), 500))
fit_mle(Poisson, rand(Poisson(4), 500))
fit(Normal, data)   # fit は fit_mle を呼ぶ（分布による）
```

## 3.3 一般の場合：対数尤度を自分で最適化

閉形式が無い・打ち切りがある・独自分布、といった場合は対数尤度を直接最適化します。

### 負の対数尤度を定義して Optim で最小化

```julia
using Distributions, Optim

data = rand(Gamma(2.5, 1.8), 500)

# パラメータベクトル θ = [α, θ] を受け取り、負の対数尤度を返す
function nll(params)
    α, scale = params
    (α <= 0 || scale <= 0) && return Inf   # 制約違反は棄却
    d = Gamma(α, scale)
    return -sum(logpdf.(d, data))           # logpdf をブロードキャスト
end

# 初期値から最適化（Nelder-Mead）
result = optimize(nll, [1.0, 1.0])
α̂, scalê = Optim.minimizer(result)
println("α̂ = $α̂, scalê = $scalê")
```

### 勾配を使った高速化（自動微分）

`ForwardDiff` で勾配を自動計算し、L-BFGSに渡します。手で微分する必要はありません。

```julia
using Optim, ForwardDiff

# 勾配を自動微分で供給（autodiff=:forward）
result = optimize(nll, [1.0, 1.0], LBFGS(); autodiff = :forward)
Optim.minimizer(result)
```

### パラメータ制約は変数変換で扱う

正値制約（σ>0 など）は `log` 変換で無制約化するのが定石です（境界での数値不安定を避ける）。

```julia
function nll_unconstrained(logparams)
    α, scale = exp.(logparams)    # 実数全域 → 正の値へ
    d = Gamma(α, scale)
    return -sum(logpdf.(d, data))
end

res = optimize(nll_unconstrained, log.([1.0, 1.0]), LBFGS(); autodiff=:forward)
α̂, scalê = exp.(Optim.minimizer(res))
```

## 3.4 標準誤差・信頼区間（観測情報行列）

MLEの漸近分散は、負の対数尤度のヘッセ行列（観測情報行列）の逆行列から得られます。`ForwardDiff` でヘッセ行列も自動計算できます。

```julia
using ForwardDiff, LinearAlgebra

θ̂ = Optim.minimizer(res)                     # 無制約パラメータの最適値
H = ForwardDiff.hessian(nll_unconstrained, θ̂)  # 観測情報行列
Σ = inv(H)                                     # 漸近共分散（無制約スケール）
se = sqrt.(diag(Σ))                            # 標準誤差

# 95%信頼区間（無制約スケールで作り、必要なら exp で戻す）
ci_lower = θ̂ .- 1.96 .* se
ci_upper = θ̂ .+ 1.96 .* se
println("95% CI (log scale): ", collect(zip(ci_lower, ci_upper)))
```

> 変数変換した場合、CIは変換後のスケールで作り、`exp` で元スケールに写すと非対称な区間が得られます（デルタ法より素直）。

## 3.5 実践例：線形回帰のMLE（正規誤差）

最小二乗が正規誤差のMLEと一致することを、明示的な尤度で確認します。

```julia
using Distributions, Optim, ForwardDiff, Random
Random.seed!(1)

# データ生成: y = 1.5 + 2.0 x + ε,  ε ~ N(0, 0.7)
n = 200
x = randn(n)
y = 1.5 .+ 2.0 .* x .+ 0.7 .* randn(n)

# パラメータ θ = [β0, β1, log σ]
function nll_lm(θ)
    β0, β1, logσ = θ
    σ = exp(logσ)
    μ = β0 .+ β1 .* x
    return -sum(logpdf.(Normal.(μ, σ), y))
end

res = optimize(nll_lm, [0.0, 0.0, 0.0], LBFGS(); autodiff=:forward)
β0̂, β1̂, logσ̂ = Optim.minimizer(res)
println("β0=$(β0̂), β1=$(β1̂), σ=$(exp(logσ̂))")

# 標準誤差
H = ForwardDiff.hessian(nll_lm, Optim.minimizer(res))
se = sqrt.(diag(inv(H)))
println("SE: ", se)
```

## 3.6 混合分布のMLE（EMの代替としての直接最適化）

2成分正規混合を、混合比をロジット変換して直接最適化する例。EMを書かずとも自動微分＋L-BFGSで解けます。

```julia
using Distributions, Optim, StatsFuns

# 真の混合からサンプル
mix = MixtureModel([Normal(-2, 1), Normal(3, 1.5)], [0.4, 0.6])
data = rand(mix, 1000)

function nll_mix(θ)
    μ1, logσ1, μ2, logσ2, logitw = θ
    w = logistic(logitw)          # StatsFuns: 0..1へ
    d1 = Normal(μ1, exp(logσ1))
    d2 = Normal(μ2, exp(logσ2))
    # 各点の対数尤度を logsumexp で数値安定に合成
    ll = sum(logaddexp(log(w) + logpdf(d1, x),
                       log(1-w) + logpdf(d2, x)) for x in data)
    return -ll
end

init = [-1.0, 0.0, 1.0, 0.0, 0.0]
res = optimize(nll_mix, init, LBFGS(); autodiff=:forward)
Optim.minimizer(res)
```

> `logaddexp`/`logsumexp`（LogExpFunctions / StatsFuns）は混合・対数尤度合成での桁あふれを防ぐ必須イディオムです。

## 3.7 モデル比較（AIC / BIC）

```julia
loglik = -Optim.minimum(res)        # 最大対数尤度（NLLの符号反転）
k = length(Optim.minimizer(res))    # パラメータ数
n = length(data)
aic = 2k - 2loglik
bic = k * log(n) - 2loglik
println("AIC=$aic, BIC=$bic")
```

---

**まとめ**: 単純な分布は `fit_mle` で即完了。一般には「負の対数尤度を関数化 → 正値は `log` 変換で無制約化 → `optimize(..., LBFGS(); autodiff=:forward)` → ヘッセ行列から標準誤差」という流れが定型。自動微分が標準で組み込めるため、手計算の勾配・ヘッセは不要です。次章では同じパラメータ推定をベイズの枠組みで行います。
