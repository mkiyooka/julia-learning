using Pkg
Pkg.activate(dirname(@__DIR__))

using Random, Plots

function gillespie_sir(S0, I0, R0, β, γ, tmax; seed = 42)
    rng = Xoshiro(seed)
    S, I, R = S0, I0, R0
    t = 0.0
    ts = [t]
    Ss, Is, Rs = [S], [I], [R]

    while t < tmax && I > 0
        rate_inf = β * S * I
        rate_rec = γ * I
        total = rate_inf + rate_rec
        total == 0 && break

        dt = -log(rand(rng)) / total
        t += dt

        if rand(rng) < rate_inf / total
            S -= 1
            I += 1
        else
            I -= 1
            R += 1
        end

        push!(ts, t)
        push!(Ss, S)
        push!(Is, I)
        push!(Rs, R)
    end
    return ts, Ss, Is, Rs
end

println("Running Gillespie SIR simulation...")
ts, Ss, Is, Rs = gillespie_sir(990, 10, 0, 0.001, 0.1, 100.0)

plt = plot(
    ts,
    [Ss Is Rs];
    label = ["S" "I" "R"],
    xlabel = "time",
    ylabel = "count",
    title = "Gillespie SIR",
    lw = 2,
)
display(plt)
println("Final: S=$(Ss[end]), I=$(Is[end]), R=$(Rs[end])")
