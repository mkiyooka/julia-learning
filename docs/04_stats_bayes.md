# 04. 統計② ベイズ推定（単一・階層モデル、MCMC、ADVI）

`Turing.jl` を用いて、確率モデルを宣言的に書き、MCMC（NUTS）と変分推論（ADVI）の両方で推定します。Pythonの PyMC / NumPyro、Rの brms/Stan に対応するレイヤです。

## 4.1 パッケージ

| パッケージ | 役割 |
|-----------|------|
| Turing.jl | 確率的プログラミング言語（PPL）の本体 |
| Distributions.jl | 事前分布・尤度の分布 |
| MCMCChains.jl | サンプル列の要約・診断（R̂, ESS） |
| AdvancedHMC.jl | NUTS/HMCの実装（Turingが内部利用） |
| AdvancedVI.jl | ADVIなど変分推論（Turingが内部利用） |
| StatsPlots.jl | トレースプロット等の可視化 |

```julia-repl
pkg> add Turing MCMCChains StatsPlots Distributions Random
```

> NumPyroに親しんでいる場合、Turingは「`@model` マクロでモデルを書き、`sample` で推論する」という同型の体験を提供します。バックエンドの自動微分は ForwardDiff/ReverseDiff/Zygote/Mooncake から選べます。

## 4.2 モデルの書き方：`@model` マクロ

`~` で確率変数の分布を宣言します。左辺がデータなら尤度、未観測ならパラメータになります。

```julia
using Turing, Distributions, Random
Random.seed!(0)

# データ生成：正規分布
data = rand(Normal(2.0, 1.0), 100)

@model function gaussian_model(y)
    # 事前分布
    μ ~ Normal(0, 5)
    σ ~ truncated(Normal(0, 5); lower=0)   # 正の制約付き事前

    # 尤度（観測。ベクトル化）
    y .~ Normal(μ, σ)
end
```

## 4.3 単一モデル：MCMC（NUTS）で推定

```julia
model = gaussian_model(data)

# NUTSで4チェーン・各1000サンプル（並列）
chain = sample(model, NUTS(), MCMCThreads(), 1000, 4)

# 要約統計（平均, 標準偏差, R̂, ESS が表示される）
display(chain)

# 事後平均の取り出し
using Statistics
μ_post = mean(chain[:μ])
σ_post = mean(chain[:σ])
```

`MCMCThreads()` でチェーン並列。逐次なら `sample(model, NUTS(), 1000)`、分散なら `MCMCDistributed()`。

### 収束診断

```julia
using MCMCChains
# R̂（gelman-rubin）と有効サンプル数
gelmandiag(chain)
ess(chain)

# 事後分布の分位点・信用区間
quantile(chain)
```

### 可視化

```julia
using StatsPlots
plot(chain)                 # 左：トレース、右：事後密度
# corner plot等も StatsPlots で可能
```

## 4.4 同じモデルを ADVI（変分推論）で

大規模データで高速近似が欲しいときはADVI。Turingでは `vi` 関数で実行します。

```julia
using Turing
using Turing: Variational

model = gaussian_model(data)

# 平均場ガウス近似で ADVI、10000イテレーション、勾配推定にサンプル10個
q0 = Variational.meanfield(model)
advi = ADVI(10, 10_000)        # (サンプル数, 反復数)
q = vi(model, advi)

# 近似事後からサンプリングして要約
zs = rand(q, 10_000)           # パラメータ次元 × サンプル
using Statistics
println("μ ≈ ", mean(zs[1, :]), "  σ ≈ ", mean(zs[2, :]))
```

> ADVIは内部でパラメータを実数全域へ自動変換（σ>0 などを扱う）し、平均場ガウスをKLダイバージェンス最小化で当てはめます。MCMCより速いが、事後の相関や裾を過小評価しがちな点はNumPyro/Stanと同様。MCMCで答え合わせするのが安全です。

## 4.5 線形回帰（単一モデルの実用例）

```julia
using Turing, Random
Random.seed!(2)

n = 100
x = randn(n)
y = 1.0 .+ 2.5 .* x .+ 0.5 .* randn(n)

@model function linreg(x, y)
    α ~ Normal(0, 10)
    β ~ Normal(0, 10)
    σ ~ truncated(Normal(0, 5); lower=0)
    μ = α .+ β .* x
    y .~ Normal.(μ, σ)
end

chain = sample(linreg(x, y), NUTS(), 2000)
# α≈1.0, β≈2.5, σ≈0.5 に集中するはず
```

## 4.6 階層モデル（マルチレベル / 部分プーリング）

グループごとに切片が異なるが、共通の母集団分布から生成される、という典型的な階層構造。Rの `lme4`、Stanの非中心化パラメータ化に対応します。

```julia
using Turing, Random
Random.seed!(7)

# 擬似データ：8グループ、各グループに異なる切片
n_groups = 8
group_means = rand(Normal(5, 2), n_groups)
group = repeat(1:n_groups, inner=20)            # 各群20観測
y = [rand(Normal(group_means[g], 1.0)) for g in group]

@model function hierarchical(y, group, n_groups)
    # ハイパー事前（母集団レベル）
    μ_pop ~ Normal(0, 10)
    τ     ~ truncated(Normal(0, 5); lower=0)   # 群間ばらつき
    σ     ~ truncated(Normal(0, 5); lower=0)   # 群内ばらつき

    # 非中心化パラメータ化（サンプリング効率が大幅に向上する定石）
    z ~ filldist(Normal(0, 1), n_groups)
    α = μ_pop .+ τ .* z                          # 各群の切片

    # 尤度
    for i in eachindex(y)
        y[i] ~ Normal(α[group[i]], σ)
    end
end

chain = sample(hierarchical(y, group, n_groups),
               NUTS(), MCMCThreads(), 1000, 4)

# 各群の推定切片（再構成）
using Statistics
μ̂  = mean(chain[:μ_pop])
τ̂  = mean(chain[:τ])
ẑ  = [mean(chain[Symbol("z[$g]")]) for g in 1:n_groups]
α̂  = μ̂ .+ τ̂ .* ẑ
println("推定された群別切片: ", round.(α̂, digits=2))
```

> **非中心化パラメータ化（non-centered parameterization）**は階層モデルで `τ` が小さいときの「漏斗（funnel）」問題を避けるための重要テクニック。`z ~ Normal(0,1)` を引いて `α = μ + τ*z` と変換します。

### 階層モデルを ADVI で

```julia
model_h = hierarchical(y, group, n_groups)
q = vi(model_h, ADVI(10, 5_000))
zs = rand(q, 5_000)
# zs の各行が各潜在パラメータに対応。mean(zs[i, :]) で近似事後平均
```

## 4.7 事後予測チェック（PPC）

モデルの妥当性確認。`Missing` を渡すと予測分布からサンプリングできます。

```julia
# y を missing にしたモデルで予測サンプルを生成
@model function linreg_pred(x, y)
    α ~ Normal(0, 10); β ~ Normal(0, 10)
    σ ~ truncated(Normal(0, 5); lower=0)
    y .~ Normal.(α .+ β .* x, σ)
end

# 事後からのパラメータで新規 y を予測
pred_model = linreg_pred(x, Vector{Union{Missing,Float64}}(undef, n))
post_pred = predict(pred_model, chain)
```

## 4.8 自動微分バックエンドの選択

モデルが大きい・パラメータ次元が高いときは逆モード自動微分が有利です。

```julia
using Turing
using ADTypes
# 例：ReverseDiff をテープキャッシュ付きで使う
sample(model, NUTS(; adtype=AutoReverseDiff(compile=true)), 1000)
# 小規模なら ForwardDiff（既定）が速いことも多い
```

| 次元・形状 | 推奨AD |
|-----------|--------|
| 低次元（〜20） | ForwardDiff（既定） |
| 高次元・大規模 | ReverseDiff / Mooncake / Zygote |

---

**まとめ**: `@model` でモデルを宣言し、`sample(model, NUTS(), ...)` でMCMC、`vi(model, ADVI(...))` で変分推論。階層モデルは非中心化パラメータ化が定石。NumPyro/Stan/PyMCの知識がほぼそのまま移ります。診断は R̂・ESS を必ず確認し、ADVIの結果はMCMCで裏取りするのが安全です。
