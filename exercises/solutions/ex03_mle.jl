using Pkg
Pkg.activate(dirname(dirname(@__DIR__)))

using Distributions, Statistics, Random

function normal_loglikelihood(data, μ, σ)
    return sum(logpdf.(Normal(μ, σ), data))
end

function manual_mle_normal(data)
    μ̂ = mean(data)
    σ̂ = sqrt(mean((x - μ̂)^2 for x in data))
    return (μ̂, σ̂)
end

function make_nll(data, dist_constructor)
    return params -> -sum(logpdf.(dist_constructor(params...), data))
end

using Test
Random.seed!(42)

@testset "ex03" begin
    d = [1.0, 2.0, 3.0]
    ll = normal_loglikelihood(d, 2.0, 1.0)
    @test ll ≈ sum(logpdf.(Normal(2.0, 1.0), d))

    data = rand(Normal(3.0, 2.0), 10000)
    μ̂, σ̂ = manual_mle_normal(data)
    @test abs(μ̂ - 3.0) < 0.1
    @test abs(σ̂ - 2.0) < 0.1
end
