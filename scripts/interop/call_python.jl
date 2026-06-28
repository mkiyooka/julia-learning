using Pkg
Pkg.activate(dirname(dirname(@__DIR__)))

println("PythonCall/CondaPkg の連携サンプルです。")
println("初回は CondaPkg が Python 環境を自動構築するため時間がかかります。")
println()
println("実行するには、ルート Project.toml に PythonCall と CondaPkg を追加してください:")
println("  julia --project=. -e 'using Pkg; Pkg.add([\"PythonCall\", \"CondaPkg\"])'")
println()
println("追加後、以下のコードが動作します:")
println("""
    using PythonCall
    np = pyimport("numpy")
    a = np.array([1.0, 2.0, 3.0])
    println("numpy array: ", a)
    println("mean: ", np.mean(a))
""")
