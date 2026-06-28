using Pkg
Pkg.activate(dirname(@__DIR__))

using DifferentialEquations, Plots

N = 50
dx = 1.0 / (N + 1)
α = 0.01

function heat!(du, u, p, t)
    α = p
    n = length(u)
    du[1] = α * (-2u[1] + u[2]) / dx^2
    for i in 2:(n - 1)
        du[i] = α * (u[i - 1] - 2u[i] + u[i + 1]) / dx^2
    end
    du[n] = α * (u[n - 1] - 2u[n]) / dx^2
end

x = range(dx, 1.0 - dx, length = N)
u0 = sin.(π .* x)

prob = ODEProblem(heat!, u0, (0.0, 1.0), α)
sol = solve(prob, Tsit5(); saveat = 0.1)

plt = plot(; xlabel = "x", ylabel = "u", title = "1D Heat Equation")
for (i, t) in enumerate(sol.t)
    plot!(plt, x, sol.u[i]; label = "t=$(round(t; digits=1))")
end
display(plt)
println("Done.")
