JULIA := julia --project=.

.PHONY: setup nb fmt test strip mini-test mini-fmt

setup:          ## 依存を復元しカーネル登録
	$(JULIA) -e 'using Pkg; Pkg.instantiate(); using IJulia; installkernel("JuliaLearning", "--project=@.")'

nb:             ## ノートブック起動
	$(JULIA) -e 'using IJulia; notebook(dir="notebooks")'

fmt:            ## リポジトリ全体を整形
	$(JULIA) -e 'using JuliaFormatter; format(["scripts","exercises","MiniProject"])'

test:           ## 演習の解答を検証
	$(JULIA) exercises/solutions/ex01_basics.jl
	$(JULIA) exercises/solutions/ex03_mle.jl
	$(JULIA) exercises/solutions/ex06_numerics.jl

strip:          ## 全ノートブックの出力を除去
	uvx nbstripout notebooks/*.ipynb

mini-test:      ## MiniProjectのテスト
	cd MiniProject && julia --project=. -e 'using Pkg; Pkg.test()'

mini-fmt:       ## MiniProjectを整形
	cd MiniProject && julia --project=. -e 'using JuliaFormatter; format(".")'
