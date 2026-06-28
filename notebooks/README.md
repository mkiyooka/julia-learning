# notebooks

章ごとの実行可能ノートブック（ipynb が正本）。

## カーネル設定

```julia
using Pkg; Pkg.activate(".")
using IJulia
installkernel("JuliaLearning", "--project=@.")
```

## 起動方法

```bash
julia --project=. -e 'using IJulia; notebook(dir="notebooks")'
```

または VSCode / JupyterLab から `JuliaLearning` カーネルを選択。

## ノートブック一覧

- `01_basics.ipynb` -- 基本文法
- `02_idiomatic.ipynb` -- Julia らしいコーディング
- `03_stats_mle.ipynb` -- 最尤推定
- `04_stats_bayes.ipynb` -- ベイズ推論
- `05_stats_glm_gam.ipynb` -- GLM/GAM
- `06_numerics.ipynb` -- 数値解析
- `07_simulation.ipynb` -- シミュレーション
- `08_ml.ipynb` -- 機械学習
- `09_visualization.ipynb` -- 可視化
