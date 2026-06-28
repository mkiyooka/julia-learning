using Pkg
Pkg.activate(dirname(dirname(@__DIR__)))

using LinearAlgebra

function trapezoid(f, a, b, n)
    h = (b - a) / n
    s = (f(a) + f(b)) / 2
    for i in 1:(n - 1)
        s += f(a + i * h)
    end
    return h * s
end

function newton(f, df, x0; tol = 1e-10, maxiter = 100)
    x = x0
    for _ in 1:maxiter
        fx = f(x)
        abs(fx) < tol && return x
        x -= fx / df(x)
    end
    return x
end

function jacobi(A, b, x0; tol = 1e-8, maxiter = 1000)
    n = length(b)
    x = copy(x0)
    x_new = similar(x)
    for _ in 1:maxiter
        for i in 1:n
            s = b[i]
            for j in 1:n
                j != i && (s -= A[i, j] * x[j])
            end
            x_new[i] = s / A[i, i]
        end
        norm(x_new - x) < tol && return x_new
        x .= x_new
    end
    return x
end

using Test

@testset "ex06" begin
    @test abs(trapezoid(sin, 0, π, 1000) - 2.0) < 1e-5
    @test abs(trapezoid(x -> x^2, 0, 1, 1000) - 1 / 3) < 1e-5

    root = newton(x -> x^2 - 2, x -> 2x, 1.0)
    @test abs(root - sqrt(2)) < 1e-10

    A = [4.0 1.0; 1.0 3.0]
    b = [1.0, 2.0]
    x = jacobi(A, b, zeros(2))
    @test norm(A * x - b) < 1e-6
end
