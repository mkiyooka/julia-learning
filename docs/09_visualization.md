# 09. 可視化ライブラリ（比較と使い分け）

Juliaの可視化は複数の有力な選択肢があり、用途で使い分けます。本章では主要ライブラリを比較し、それぞれの典型コードを示します。

## 9.1 比較一覧

| ライブラリ | 特徴 | 速度/TTFX | 対話性 | おすすめ用途 |
|-----------|------|----------|--------|-------------|
| **Plots.jl** | 統一APIで複数バックエンドを切替 | 初回コンパイル重め | バックエンド依存 | 汎用・入門・論文図 |
| **Makie.jl** | 高性能・GPU描画・対話・3D・アニメ | 初回重いが描画は最速級 | 非常に高い | 大規模データ・対話・3D・出版品質 |
| **Gadfly.jl** | グラマー・オブ・グラフィックス（ggplot流） | 中 | 低 | 統計図・宣言的記述 |
| **AlgebraOfGraphics.jl** | Makie上のggplot流文法 | Makie準拠 | 高 | 統計図＋Makieの性能 |
| **UnicodePlots.jl** | 端末内テキスト描画 | 即時 | なし | REPL/SSH/ログ確認 |
| **VegaLite.jl** | Vega-Lite（宣言的・Web） | 中 | 高（ブラウザ） | インタラクティブWeb図 |

**指針**:

- 迷ったら **Plots.jl**（学習コスト最小、情報も豊富）
- 大規模データ・3D・アニメ・対話・出版品質なら **Makie.jl**
- ggplot2に慣れていて統計図中心なら **AlgebraOfGraphics.jl**（Makieベース）または Gadfly.jl
- リモートやログで素早く形を見たいだけなら **UnicodePlots.jl**

## 9.2 Plots.jl — 統一フロントエンド

「一つのコードで複数のバックエンド（GR, PlotlyJS, PythonPlot等）を切替えられる」のが思想。既定のGRバックエンドは高速で論文図に十分です。

```julia
using Plots
gr()                       # バックエンド選択（既定）。plotlyjs() で対話的に

x = range(0, 2π, length=200)
plot(x, sin.(x), label="sin", lw=2)
plot!(x, cos.(x), label="cos", ls=:dash)   # ! で重ね描き
xlabel!("x"); ylabel!("y"); title!("三角関数")
savefig("trig.png")        # png/pdf/svg で保存
```

### よく使う種類

```julia
scatter(randn(100), randn(100))                 # 散布図
histogram(randn(1000), bins=30)                  # ヒストグラム
heatmap(rand(10, 10))                            # ヒートマップ
plot(rand(10, 3), layout=(3,1))                  # サブプロット
bar(["A","B","C"], [3, 7, 2])                    # 棒グラフ
```

### StatsPlots.jl（統計用の拡張）

```julia
using StatsPlots, DataFrames
df = DataFrame(g=rand(["X","Y"], 100), v=randn(100))
@df df boxplot(:g, :v)            # データフレーム連携マクロ
@df df density(:v, group=:g)      # 群別カーネル密度
corrplot(randn(100, 3))           # 相関プロット行列
```

第4章のMCMCチェーン可視化（`plot(chain)`）もStatsPlotsが担います。

## 9.3 Makie.jl — 高性能・対話・3D

バックエンドが3つ:

- **GLMakie**: GPU・対話ウィンドウ（ローカルでグリグリ動かす）
- **CairoMakie**: 静的・ベクタ出力（論文・印刷品質のpdf/svg）
- **WGLMakie**: ブラウザ/ノートブック向け

```julia
using CairoMakie         # 出版品質の静的図なら Cairo

fig = Figure(resolution=(800, 500))
ax = Axis(fig[1, 1], xlabel="x", ylabel="y", title="Makieの例")
x = range(0, 10, length=300)
lines!(ax, x, sin.(x), label="sin", linewidth=2)
scatter!(ax, x[1:10:end], sin.(x[1:10:end]), color=:red)
axislegend(ax)
save("makie_plot.pdf", fig)
```

### 対話・3D・アニメーション

```julia
using GLMakie     # 対話ウィンドウ

# 3Dサーフェス
xs = range(-3, 3, length=50); ys = range(-3, 3, length=50)
zs = [exp(-(x^2+y^2)) for x in xs, y in ys]
surface(xs, ys, zs)

# アニメーション（時間発展シミュレーションの可視化に最適）
fig = Figure(); ax = Axis(fig[1,1])
t = Observable(0.0)
ys = @lift(sin.(xs .+ $t))             # Observableで反応的に更新
lines!(ax, xs, ys)
record(fig, "wave.mp4", range(0, 2π, length=120)) do τ
    t[] = τ
end
```

> 第6・7章のPDE解やシミュレーションの時間発展は、MakieのObservable＋`record` でアニメーション化するのが定番です。

## 9.4 AlgebraOfGraphics.jl — Makie上のggplot文法

「データ × 写像 × 幾何」を `*`（重ね）と `+`（並置）の代数で組み立てます。ggplot2のレイヤ思想に近く、Makieの性能を享受できます。

```julia
using AlgebraOfGraphics, CairoMakie, DataFrames
df = DataFrame(x=randn(200), y=randn(200), g=rand(["a","b"], 200))

plt = data(df) *
      mapping(:x, :y, color=:g) *
      (visual(Scatter) + linear())     # 散布図＋線形回帰の重ね
draw(plt)
```

```julia
# ファセット（小分けパネル）
data(df) * mapping(:x, :y, layout=:g) * visual(Scatter) |> draw
```

## 9.5 Gadfly.jl — 純Julia版ggplot

宣言的でggplot2に近い。やや低速・開発は緩やかですが、統計図を宣言的に書きたいとき選択肢になります。

```julia
using Gadfly, DataFrames
df = DataFrame(x=1:10, y=rand(10), g=repeat(["A","B"], 5))
plot(df, x=:x, y=:y, color=:g, Geom.point, Geom.line)
```

## 9.6 UnicodePlots.jl — 端末内プロット

SSH先・ログ・CIで「とりあえず形を見たい」とき即座に使えます。依存も軽い。

```julia
using UnicodePlots
lineplot(1:10, (1:10).^2, title="二乗")
histogram(randn(1000))
scatterplot(randn(50), randn(50))
heatmap(rand(10, 10))
```

## 9.7 VegaLite.jl — 宣言的インタラクティブ

Vega-Lite仕様をJuliaから生成。ブラウザでズーム・選択・ツールチップが効きます。

```julia
using VegaLite, DataFrames
df = DataFrame(x=randn(100), y=randn(100))
df |> @vlplot(:point, x=:x, y=:y, width=400, height=300)
```

## 9.8 実務での選び方フローチャート

```text
端末/ログで素早く確認だけ？        → UnicodePlots.jl
出版品質の静的図（pdf/svg）？       → CairoMakie もしくは Plots.jl(GR)
3D・大規模点群・対話・アニメ？      → GLMakie
ggplot2流の宣言的統計図がよい？     → AlgebraOfGraphics.jl（Makie）/ Gadfly.jl
Webで配るインタラクティブ図？       → VegaLite.jl / WGLMakie / Plots.jl(plotlyjs)
とにかく汎用で情報が多いのがよい？  → Plots.jl
```

## 9.9 日本語フォントの注意

CJK文字を含む図ではフォント指定が必要です。

```julia
# Plots.jl(GR) の場合
using Plots
default(fontfamily="Noto Sans CJK JP")     # システムに導入済みのCJKフォント
plot(1:3, 1:3, title="日本語タイトル")

# Makie の場合
using CairoMakie
fig = Figure(fonts=(; regular="Noto Sans CJK JP"))
```

フォントが見つからない場合は文字化け（豆腐）になるため、`Noto Sans CJK JP` などをシステムに導入し、フォント名を正確に指定します。

---

**まとめ**: 汎用は Plots.jl、性能・3D・対話・アニメは Makie、ggplot流統計図は AlgebraOfGraphics（Makie上）か Gadfly、端末確認は UnicodePlots、Web配布は VegaLite。シミュレーションの時間発展可視化には Makie の Observable＋record が強力です。
