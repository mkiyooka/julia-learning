# 06. 数値解析：数値積分・連立一次方程式・微分方程式

Juliaは数値計算が最大の得意分野です。本章では数値積分、線形ソルバ、そして熱伝導・波動方程式を扱います。SciML エコシステム（`DifferentialEquations.jl` 等）の存在感が特に大きい領域です。

## 6.1 数値積分

### 1次元：`QuadGK.jl`（適応ガウス・クロンロッド）

`scipy.integrate.quad` 相当。高精度・誤差推定付き。

```julia
using QuadGK

# ∫₀^π sin(x) dx = 2
val, err = quadgk(sin, 0, π)
println("値 = $val, 推定誤差 = $err")

# 無限区間も可
quadgk(x -> exp(-x^2), -Inf, Inf)   # ≈ √π

# 特異点を区間に渡せる（分点指定）
quadgk(x -> 1/sqrt(x), 0, 1)
```

### 多次元：`HCubature.jl`

```julia
using HCubature

# 2次元：∫∫ over [0,1]² of x*y dx dy = 1/4
val, err = hcubature(p -> p[1]*p[2], [0, 0], [1, 1])
```

### モンテカルロ積分（高次元・確率的）

高次元では決定論的求積が破綻するためモンテカルロが有効です。

```julia
using Random, Statistics
Random.seed!(0)

# 単位球（d次元）の体積をモンテカルロで
function mc_ball_volume(d, n)
    inside = 0
    for _ in 1:n
        x = rand(d) .* 2 .- 1          # [-1,1]^d
        sum(abs2, x) <= 1 && (inside += 1)
    end
    cube_vol = 2.0^d
    return cube_vol * inside / n
end
mc_ball_volume(3, 10^6)   # ≈ 4/3 π ≈ 4.18
```

準モンテカルロ（低食い違い列）は `Sobol.jl` / `QuasiMonteCarlo.jl` を使うと収束が速くなります。

### ガウス求積の重み・節点を直接使う

```julia
using FastGaussQuadrature
nodes, weights = gausslegendre(64)       # [-1,1]上の節点と重み
# ∫_a^b f を区間変換して求める
a, b = 0.0, π
f(x) = sin(x)
scaled = (b-a)/2 .* nodes .+ (a+b)/2
val = (b-a)/2 * sum(weights .* f.(scaled))   # ≈ 2
```

`gausshermite`, `gausslaguerre` も同梱（重み付き積分・期待値計算に有用）。

## 6.2 連立一次方程式

### 基本：バックスラッシュ演算子 `\`

`A x = b` を解く最も直接的な方法。Juliaは行列の性質を見て適切なアルゴリズムを自動選択します（MATLAB流）。

```julia
using LinearAlgebra

A = [2.0 1.0; 1.0 3.0]
b = [3.0, 5.0]
x = A \ b            # 直接解。LU分解が内部で使われる
println(x)           # [0.8, 1.4]

A * x ≈ b            # 検算 true
```

### 行列の構造を型で伝えて高速化

`\` は引数の**型**でアルゴリズムを選びます。対称・三角・帯などを型でラップすると最適なソルバが走ります（多重ディスパッチの好例）。

```julia
using LinearAlgebra

# 対称正定値 → コレスキー分解が選ばれる
As = Symmetric([4.0 1.0; 1.0 3.0])
As \ b

# 明示的に分解を再利用（同じAで複数bを解くとき）
F = cholesky(As)
x1 = F \ b
x2 = F \ [1.0, 2.0]   # 再分解せず高速

# LU・QR分解も同様
lu(A); qr(A); svd(A)
```

### 疎行列（大規模・PDE離散化で頻出）

```julia
using SparseArrays, LinearAlgebra

# 疎行列の構築（I, J, V 形式）
n = 1000
A = spdiagm(-1 => fill(-1.0, n-1),
             0 => fill( 2.0, n),
             1 => fill(-1.0, n-1))   # 1次元ラプラシアン（三重対角）
b = ones(n)
x = A \ b                            # 疎ソルバ（自動でUMFPACK等）
```

### 反復法（超大規模）

直接法が使えない規模では `IterativeSolvers.jl` / `Krylov.jl` の共役勾配法やGMRES:

```julia
using IterativeSolvers
x = cg(A, b)            # 対称正定値 → 共役勾配法
x = gmres(A, b)         # 一般行列 → GMRES
```

## 6.3 常微分方程式：`DifferentialEquations.jl`

PDEの前に、SciMLの中心 `DifferentialEquations.jl` でODEの基本形を押さえます（scipy.integrate.solve_ivpの強力版）。

```julia
using OrdinaryDiffEq    # DifferentialEquations の軽量サブセット

# du/dt = -k u （指数減衰）
function decay!(du, u, p, t)
    du[1] = -p.k * u[1]
end

u0 = [1.0]
tspan = (0.0, 5.0)
p = (k = 0.7,)
prob = ODEProblem(decay!, u0, tspan, p)
sol = solve(prob, Tsit5())     # 5次のルンゲクッタ
sol(2.5)                       # 任意時刻で連続補間
# plot(sol)
```

ソルバは問題の硬さで選びます：非硬性は `Tsit5()`、硬性は `Rosenbrock23()` や `KenCarp4()`。`solve(prob)`（アルゴリズム省略）で自動選択も可能です。

## 6.4 熱伝導方程式（放物型PDE）

1次元熱伝導方程式 ∂u/∂t = α ∂²u/∂x² を**手法の解剖が見える形**で2通り示します。

### 方法A：陽解法を自分で書く（FTCS）

```julia
using LinearAlgebra

function heat_explicit(; L=1.0, nx=101, α=0.01, T=2.0)
    dx = L / (nx - 1)
    dt = 0.4 * dx^2 / α                 # 安定条件 dt ≤ dx²/(2α)
    nt = ceil(Int, T / dt)
    x = range(0, L; length=nx)

    # 初期条件：中央にパルス
    u = exp.(-100 .* (x .- 0.5).^2) |> collect
    unew = similar(u)

    r = α * dt / dx^2
    for _ in 1:nt
        @inbounds for i in 2:nx-1
            unew[i] = u[i] + r * (u[i+1] - 2u[i] + u[i-1])
        end
        unew[1] = 0.0; unew[end] = 0.0   # ディリクレ境界
        u, unew = unew, u                # バッファ交換（アロケーションなし）
    end
    return x, u
end

x, u = heat_explicit()
```

### 方法B：MethodOfLines.jl で記号的に解く（推奨）

PDEを記号で宣言し、自動で空間離散化（線の方法）してODEソルバに渡します。境界条件・係数の扱いが宣言的で、間違いが少ない。

```julia
using MethodOfLines, ModelingToolkit, OrdinaryDiffEq, DomainSets

@parameters t x
@variables u(..)
Dt  = Differential(t)
Dxx = Differential(x)^2
α = 0.01

# PDE
eq = Dt(u(t, x)) ~ α * Dxx(u(t, x))

# 境界・初期条件
domains = [t ∈ Interval(0.0, 2.0), x ∈ Interval(0.0, 1.0)]
bcs = [u(0, x) ~ exp(-100*(x-0.5)^2),   # 初期条件
       u(t, 0) ~ 0.0,                    # 左端
       u(t, 1) ~ 0.0]                    # 右端

@named pdesys = PDESystem(eq, bcs, domains, [t, x], [u(t, x)])

# 空間を有限差分で離散化（dx刻み）
dx = 0.01
discretization = MOLFiniteDifference([x => dx], t)
prob = discretize(pdesys, discretization)
sol = solve(prob, Tsit5(), saveat=0.1)
# sol[u(t,x)] で時空間解を取得
```

## 6.5 波動方程式（双曲型PDE）

∂²u/∂t² = c² ∂²u/∂x²。2階時間微分なので、速度変数を導入して1階系に落とすか、MethodOfLinesに直接渡します。

### MethodOfLines.jl による宣言的解法

```julia
using MethodOfLines, ModelingToolkit, OrdinaryDiffEq, DomainSets

@parameters t x
@variables u(..)
Dtt = Differential(t)^2
Dt  = Differential(t)
Dxx = Differential(x)^2
c = 1.0

eq = Dtt(u(t, x)) ~ c^2 * Dxx(u(t, x))

domains = [t ∈ Interval(0.0, 2.0), x ∈ Interval(0.0, 1.0)]
bcs = [u(0, x) ~ sin(π*x),        # 初期変位
       Dt(u(0, x)) ~ 0.0,          # 初期速度ゼロ
       u(t, 0) ~ 0.0,
       u(t, 1) ~ 0.0]

@named wavesys = PDESystem(eq, bcs, domains, [t, x], [u(t, x)])
disc = MOLFiniteDifference([x => 0.01], t)
prob = discretize(wavesys, disc)
sol = solve(prob, Tsit5(), saveat=0.05)
```

### 自前の蛙跳び（leapfrog）法

教育目的に、2階中心差分で直接時間発展させる古典的スキーム:

```julia
function wave_leapfrog(; L=1.0, nx=201, c=1.0, T=2.0)
    dx = L/(nx-1)
    dt = 0.5 * dx / c                 # CFL条件 c*dt/dx ≤ 1
    nt = ceil(Int, T/dt)
    x = range(0, L; length=nx)
    r2 = (c*dt/dx)^2

    u_prev = sin.(π .* x) |> collect    # u(0)
    u_curr = copy(u_prev)               # 初期速度0なので u(dt)≈u(0) を一次近似で補正
    @inbounds for i in 2:nx-1           # 最初の一歩だけ片側差分
        u_curr[i] = u_prev[i] + 0.5*r2*(u_prev[i+1]-2u_prev[i]+u_prev[i-1])
    end
    u_next = similar(u_curr)

    for _ in 1:nt
        @inbounds for i in 2:nx-1
            u_next[i] = 2u_curr[i] - u_prev[i] +
                        r2*(u_curr[i+1] - 2u_curr[i] + u_curr[i-1])
        end
        u_next[1] = 0.0; u_next[end] = 0.0
        u_prev, u_curr, u_next = u_curr, u_next, u_prev  # 3バッファ循環
    end
    return x, u_curr
end
x, u = wave_leapfrog()
```

## 6.6 自動微分との合成（SciMLの真価）

DifferentialEquations.jlの解は微分可能で、パラメータ推定や最適制御に直結します。ODEのパラメータをデータに当てはめる例:

```julia
using OrdinaryDiffEq, Optimization, OptimizationOptimJL, ForwardDiff

# 真のパラメータでデータ生成
function lotka!(du, u, p, t)
    du[1] = p[1]*u[1] - p[2]*u[1]*u[2]
    du[2] = -p[3]*u[2] + p[4]*u[1]*u[2]
end
u0 = [1.0, 1.0]; tspan = (0.0, 10.0)
p_true = [1.5, 1.0, 3.0, 1.0]
sol_true = solve(ODEProblem(lotka!, u0, tspan, p_true), Tsit5(), saveat=0.5)
data = Array(sol_true)

# 損失：パラメータpでの解とデータの二乗誤差
function loss(p, _)
    sol = solve(ODEProblem(lotka!, u0, tspan, p), Tsit5(), saveat=0.5)
    return sum(abs2, Array(sol) .- data)
end

optf = OptimizationFunction(loss, AutoForwardDiff())
optprob = OptimizationProblem(optf, [1.0, 1.0, 1.0, 1.0])
res = solve(optprob, OptimizationOptimJL.BFGS())
println("推定パラメータ: ", res.u)   # p_true に近づく
```

これは「微分方程式を通した自動微分」であり、Pythonでは複雑な実装が必要な処理がJuliaでは数行で書けます。

---

**まとめ**: 積分は `quadgk`（1次元）/`hcubature`（多次元）/モンテカルロ（高次元）。線形系は `\` が型を見て最適ソルバを自動選択、疎行列・反復法も統一インターフェース。PDEは `MethodOfLines.jl` で宣言的に解くのが安全で、教育目的には自前FTCS/leapfrogも有効。SciMLは解そのものが微分可能で、推定・最適化と地続きなのが最大の強みです。
