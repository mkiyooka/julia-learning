# interop

10章（他言語連携）のサンプル。

## C 連携

```bash
bash scripts/interop/c/build.sh
julia --project=. scripts/interop/call_c.jl
```

## Python 連携

```bash
julia --project=. scripts/interop/call_python.jl
```

CondaPkg が初回実行時に Python 環境を自動構築する。
