# scripts

単体実行する `.jl` ファイル。ノートブックに不向きな例（並列実行・時間計測・ビルドを伴う）を配置。

## 実行方法

```bash
julia --project=. scripts/06_heat_equation.jl
julia --project=. -t auto scripts/07_monte_carlo_threads.jl
```

## 他言語連携（10章対応）

```bash
# C 連携
bash scripts/interop/c/build.sh
julia --project=. scripts/interop/call_c.jl

# Python 連携（CondaPkg が初回に自動構築）
julia --project=. scripts/interop/call_python.jl
```
