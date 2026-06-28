# 演習 01: 基本文法
#
# 各関数を実装してください。テストコメントを外すと自己採点できます。

# Q1: 1 から n までの二乗和を返す
function sum_of_squares(n)
    error("not implemented")
end

# Q2: 文字列の配列を受け取り、各要素の長さの配列を返す
function string_lengths(strs)
    error("not implemented")
end

# Q3: フィボナッチ数列の第n項を返す（1始まり: fib(1)=1, fib(2)=1, fib(3)=2, ...）
function fib(n)
    error("not implemented")
end

# Q4: 配列から偶数のみを取り出して二乗した新しい配列を返す
function even_squares(arr)
    error("not implemented")
end

## 自己チェック（実装できたらコメントを外す）
# using Test
# @testset "ex01" begin
#     @test sum_of_squares(3) == 14
#     @test sum_of_squares(0) == 0
#     @test string_lengths(["hello", "hi", "hey"]) == [5, 2, 3]
#     @test string_lengths(String[]) == Int[]
#     @test fib(1) == 1
#     @test fib(2) == 1
#     @test fib(10) == 55
#     @test even_squares([1, 2, 3, 4, 5, 6]) == [4, 16, 36]
#     @test even_squares([1, 3, 5]) == Int[]
# end
