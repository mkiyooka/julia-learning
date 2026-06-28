# MiniProject

lint/format/test が動く小さな独立パッケージ。開発作法の練習用。

## テスト

```bash
cd MiniProject
julia --project=. -e 'using Pkg; Pkg.test()'
```

## フォーマット

```bash
julia --project=. -e 'using JuliaFormatter; format(".")'
```
