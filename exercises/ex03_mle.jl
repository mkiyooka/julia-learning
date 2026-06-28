# 演習 03: 最尤推定
#
# 各関数を実装してください。

using Pkg
Pkg.activate(dirname(@__DIR__))

# Q1: データの対数尤度を計算する（正規分布を仮定）
# data: データ配列, μ: 平均, σ: 標準偏差
function normal_loglikelihood(data, μ, σ)
    error("not implemented")
end

# Q2: データから正規分布のパラメータを手動でMLE推定する
# 解析解を使って (μ̂, σ̂) のタプルを返す
function manual_mle_normal(data)
    error("not implemented")
end

# Q3: 負の対数尤度関数を返すクロージャを作成する
# 返り値は params -> NLL の関数
function make_nll(data, dist_constructor)
    error("not implemented")
end

## 自己チェック（実装できたらコメントを外す）
# using Test, Distributions, Random
# Random.seed!(42)
# @testset "ex03" begin
#     d = [1.0, 2.0, 3.0]
#     ll = normal_loglikelihood(d, 2.0, 1.0)
#     @test ll ≈ sum(logpdf.(Normal(2.0, 1.0), d))
#
#     data = rand(Normal(3.0, 2.0), 10000)
#     μ̂, σ̂ = manual_mle_normal(data)
#     @test abs(μ̂ - 3.0) < 0.1
#     @test abs(σ̂ - 2.0) < 0.1
# end
