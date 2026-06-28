using Pkg
Pkg.activate(dirname(dirname(@__DIR__)))

libpath = joinpath(@__DIR__, "c", Sys.isapple() ? "libadd.dylib" : "libadd.so")

if !isfile(libpath)
    error(
        "共有ライブラリが見つかりません。先に bash scripts/interop/c/build.sh を実行してください。",
    )
end

result_add = ccall((:add, libpath), Int64, (Int64, Int64), 3, 4)
println("ccall add(3, 4) = $result_add")

result_mul = ccall((:multiply, libpath), Float64, (Float64, Float64), 2.5, 3.0)
println("ccall multiply(2.5, 3.0) = $result_mul")
