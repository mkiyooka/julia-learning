using Test, MiniProject, Statistics

@testset "MiniProject" begin
    @testset "running_mean" begin
        @test running_mean([1, 2, 3])[end] == 2.0
        @test running_mean([10])[1] == 10.0
        @test running_mean([1, 3, 5, 7]) ≈ [1.0, 2.0, 3.0, 4.0]
    end

    @testset "welford_var" begin
        @test welford_var([1.0, 2.0, 3.0, 4.0]) ≈ var([1.0, 2.0, 3.0, 4.0])
        @test isnan(welford_var([1.0]))
        data = randn(1000)
        @test welford_var(data) ≈ var(data) atol = 1e-10
    end
end
