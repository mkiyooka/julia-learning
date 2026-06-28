sum_of_squares(n) = sum(i^2 for i in 1:n; init = 0)

string_lengths(strs) = [length(s) for s in strs]

function fib(n)
    n <= 2 && return 1
    a, b = 1, 1
    for _ in 3:n
        a, b = b, a + b
    end
    return b
end

even_squares(arr) = [x^2 for x in arr if iseven(x)]

using Test
@testset "ex01" begin
    @test sum_of_squares(3) == 14
    @test sum_of_squares(0) == 0
    @test string_lengths(["hello", "hi", "hey"]) == [5, 2, 3]
    @test string_lengths(String[]) == Int[]
    @test fib(1) == 1
    @test fib(2) == 1
    @test fib(10) == 55
    @test even_squares([1, 2, 3, 4, 5, 6]) == [4, 16, 36]
    @test even_squares([1, 3, 5]) == Int[]
end
