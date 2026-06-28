module MiniProject

export running_mean, welford_var

running_mean(x) = cumsum(x) ./ (1:length(x))

function welford_var(x)
    n = 0
    mean = 0.0
    M2 = 0.0
    for xi in x
        n += 1
        d = xi - mean
        mean += d / n
        M2 += d * (xi - mean)
    end
    return n < 2 ? NaN : M2 / (n - 1)
end

end
