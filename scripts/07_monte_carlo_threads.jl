using Pkg
Pkg.activate(dirname(@__DIR__))

using Random, Base.Threads

function estimate_pi_chunk(n, seed)
    rng = Xoshiro(seed)
    inside = 0
    for _ in 1:n
        x, y = rand(rng), rand(rng)
        inside += (x^2 + y^2 <= 1.0)
    end
    return inside
end

function estimate_pi_threaded(total_n)
    nt = nthreads()
    chunk = total_n ÷ nt
    results = zeros(Int, nt)

    @threads for tid in 1:nt
        results[tid] = estimate_pi_chunk(chunk, 1000 + tid)
    end

    return 4.0 * sum(results) / (chunk * nt)
end

println("Threads: $(nthreads())")

for n in [100_000, 1_000_000, 10_000_000]
    pi_est = estimate_pi_threaded(n)
    err = abs(pi_est - π)
    println("n=$n: π ≈ $pi_est (error=$err)")
end
