# 演習 06: 数値解析
#
# 各関数を実装してください。

using Pkg
Pkg.activate(dirname(@__DIR__))

# Q1: 台形公式で数値積分する
# f: 被積分関数, a: 下限, b: 上限, n: 分割数
function trapezoid(f, a, b, n)
    error("not implemented")
end

# Q2: ニュートン法で f(x) = 0 の根を求める
# f: 関数, df: 導関数, x0: 初期値, tol: 許容誤差, maxiter: 最大反復数
function newton(f, df, x0; tol = 1e-10, maxiter = 100)
    error("not implemented")
end

# Q3: ヤコビ法で Ax = b を解く
# A: 係数行列, b: 右辺, x0: 初期値, tol: 許容誤差, maxiter: 最大反復数
function jacobi(A, b, x0; tol = 1e-8, maxiter = 1000)
    error("not implemented")
end

## 自己チェック（実装できたらコメントを外す）
# using Test
# @testset "ex06" begin
#     @test abs(trapezoid(sin, 0, π, 1000) - 2.0) < 1e-5
#     @test abs(trapezoid(x -> x^2, 0, 1, 1000) - 1/3) < 1e-5
#
#     root = newton(x -> x^2 - 2, x -> 2x, 1.0)
#     @test abs(root - sqrt(2)) < 1e-10
#
#     A = [4.0 1.0; 1.0 3.0]
#     b = [1.0, 2.0]
#     x = jacobi(A, b, zeros(2))
#     @test norm(A * x - b) < 1e-6
# end
