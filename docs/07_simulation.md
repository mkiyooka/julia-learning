# 07. 状態遷移を伴うシミュレーション

分岐の多い状態遷移シミュレーションは、Pythonでは速度が出にくくJuliaが大きく勝つ典型領域です。本章では「型安定な状態機械」「離散イベントシミュレーション」「モンテカルロ」を、再現性と性能の観点から扱います。

## 7.1 なぜJuliaが状態遷移に強いか

- 状態を**不変structや小さな具象型**で表すと、分岐先のコードが各々ネイティブにコンパイルされる
- 多重ディスパッチで `step(state, event)` を状態・イベント型ごとに分け、`if`連鎖を消せる
- 乱数は再現性のあるカウンタベースPRNG（後述）と相性が良い
- アロケーションを抑えれば、Pythonの数十〜数百倍のスループットが現実的

## 7.2 再現可能な乱数

`Random` 標準ライブラリに加え、分散・並列モンテカルロでは**カウンタベースPRNG**が重要です。`Random123.jl`（Philox/Threefry）はストリーム分割が容易で、ワーカー間・アーキテクチャ間で再現性が保てます。

```julia
using Random

# 基本：シードを固定したMersenneTwister/Xoshiro
rng = Xoshiro(1234)        # Julia 1.7+ の既定アルゴリズム
rand(rng, 5)

# 並列：タスクごとに独立ストリームを作る
rngs = [Xoshiro(1000 + i) for i in 1:nthreads()]
```

```julia
# カウンタベース（分散MC・再現性重視）
using Random123
r = Philox4x(0x12345678)        # キーで初期化
set_counter!(r, 0)
rand(r, Float64, 4)
```

> ストリーム分割（ジョブIDをカウンタに写す）により、「どのワーカーでも、同じジョブIDなら同じ乱数列」を保証できます。分散モンテカルロの再現性設計の要です。

## 7.3 型安定な有限状態機械（FSM）

信号機の例。状態を`enum`的なシングルトン型で表し、遷移を多重ディスパッチで書きます。

```julia
# 状態を型として定義（@enum でも良いが、型にするとディスパッチできる）
abstract type TrafficState end
struct Red    <: TrafficState end
struct Green  <: TrafficState end
struct Yellow <: TrafficState end

# 遷移規則：next(state) を状態型ごとに定義（分岐なし）
next(::Red)    = Green()
next(::Green)  = Yellow()
next(::Yellow) = Red()

# 滞在時間も型ごとに
duration(::Red)    = 30
duration(::Green)  = 25
duration(::Yellow) = 5

# シミュレーション
function simulate_traffic(steps)
    state = Red()
    t = 0
    log = Tuple{Int, Symbol}[]
    for _ in 1:steps
        push!(log, (t, nameof(typeof(state))))
        t += duration(state)
        state = next(state)
    end
    return log
end

simulate_traffic(6)
```

> `@enum` を使うと値ベースで軽量ですが、`next`/`duration` を `if state == Red` で分岐することになります。状態ごとに保持データや挙動が異なる場合は型にしてディスパッチ、単純なラベルなら `@enum`、と使い分けます。

### `@enum` を使う軽量版

```julia
@enum Light RED GREEN YELLOW

function next(s::Light)
    s == RED    && return GREEN
    s == GREEN  && return YELLOW
    return RED
end
```

## 7.4 連続時間マルコフ連鎖（ギレスピー法）

化学反応・待ち行列・伝染病などの確率的状態遷移の標準アルゴリズム。SIR感染モデルを例に。

```julia
using Random
Random.seed!(0)

# SIRモデル: S+I→2I (率β/N), I→R (率γ)
function gillespie_sir(S0, I0, R0; β=0.3, γ=0.1, tmax=100.0, rng=Xoshiro(1))
    S, I, R = S0, I0, R0
    N = S0 + I0 + R0
    t = 0.0
    ts = [t]; Ss = [S]; Is = [I]; Rs = [R]

    while t < tmax && I > 0
        # 各反応の傾向（propensity）
        a_inf = β * S * I / N      # 感染
        a_rec = γ * I              # 回復
        a_tot = a_inf + a_rec
        a_tot == 0 && break

        # 次イベントまでの待ち時間（指数分布）
        τ = -log(rand(rng)) / a_tot
        t += τ

        # どの反応が起きたか
        if rand(rng) * a_tot < a_inf
            S -= 1; I += 1          # 感染
        else
            I -= 1; R += 1          # 回復
        end
        push!(ts, t); push!(Ss, S); push!(Is, I); push!(Rs, R)
    end
    return ts, Ss, Is, Rs
end

ts, S, I, R = gillespie_sir(990, 10, 0)
# plot(ts, [S I R], label=["S" "I" "R"])
```

> JumpProcesses.jl（SciML）を使うと、反応を宣言するだけでギレスピー法・τ跳躍法などを高性能な実装で利用できます。手書きは理解用、実務はライブラリ、という住み分け。

## 7.5 離散イベントシミュレーション：`ConcurrentSim.jl`

イベント駆動（待ち行列・製造ライン・ネットワーク）には、SimPy相当の `ConcurrentSim.jl`（旧SimJulia）。プロセスをコルーチンとして書けます。

```julia
using ConcurrentSim, ResumableFunctions, Random

@resumable function customer(env::Environment, server::Resource, id::Int, rng)
    arrive = now(env)
    @yield request(server)                     # 窓口が空くまで待つ
    wait_time = now(env) - arrive
    println("客$id 待ち時間 $(round(wait_time, digits=2))")
    @yield timeout(env, -log(rand(rng)) / 1.0) # サービス時間（指数分布）
    @yield release(server)
end

@resumable function source(env::Environment, server::Resource, rng)
    for i in 1:10
        @process customer(env, server, i, rng)
        @yield timeout(env, -log(rand(rng)) / 1.5)  # 到着間隔
    end
end

rng = Xoshiro(42)
env = Simulation()
server = Resource(env, 2)                    # 窓口2つ（M/M/2待ち行列）
@process source(env, server, rng)
run(env, 20.0)
```

## 7.6 大規模モンテカルロ：型安定＋スレッド並列

性能重視のモンテカルロのパターン。「多数の独立試行を回し、稀少事象をカウントする」構造を想定します。

```julia
using Base.Threads, Random

# 1試行：あるしきい値を超えたら「エラー」とカウント（雛形）
@inline function one_trial(rng, p)::Bool
    # ここに実際の状態遷移・チャネルシミュレーションが入る
    return rand(rng) < p
end

# スレッド並列モンテカルロ。各スレッドが独立RNGを持つ
function monte_carlo(n_trials, p)
    nt = nthreads()
    counts = zeros(Int, nt)                  # スレッドごとの集計（偽共有を避けるなら間隔を空ける）
    @threads for t in 1:nt
        rng = Xoshiro(hash((0xBEEF, t)))     # スレッド固有シード
        local c = 0
        # 試行をスレッド数で分割
        chunk = cld(n_trials, nt)
        for _ in 1:chunk
            c += one_trial(rng, p)
        end
        counts[t] = c
    end
    total = sum(counts)
    p̂ = total / (cld(n_trials, nt) * nt)
    se = sqrt(p̂ * (1 - p̂) / n_trials)        # 推定誤差
    return p̂, se
end

p̂, se = monte_carlo(10^8, 1e-4)
println("推定確率 = $p̂ ± $se")
```

### 重点サンプリング（稀少事象）

BER 10⁻¹² のような稀少事象を素朴MCで推定するには天文学的な試行数が要ります。重点サンプリング（提案分布で歪めて、重みで補正）が必須です。

```julia
# 提案分布 q から引き、重み w = p(x)/q(x) で補正して期待値を推定
function importance_sampling(n, logp, logq, sample_q, rng)
    acc = 0.0
    accsq = 0.0
    for _ in 1:n
        x = sample_q(rng)
        w = exp(logp(x) - logq(x))        # 尤度比（対数で計算して安定化）
        indicator = is_rare_event(x) ? 1.0 : 0.0
        contrib = indicator * w
        acc   += contrib
        accsq += contrib^2
    end
    est = acc / n
    var = (accsq / n - est^2) / n
    return est, sqrt(var)
end
```

> 提案分布の設計（チャネルやノイズを稀少事象方向にシフトする）が肝で、ここはドメイン知識依存。Juliaなら `logp`/`logq`/`sample_q` を関数引数で差し替えられ、型安定なまま高速に回せます。

## 7.7 エージェントベースモデル：`Agents.jl`

多数の相互作用するエージェント（群衆・生態系・市場）には `Agents.jl`。エージェントを型で定義し、ステップ関数を書きます。

```julia
using Agents

@agent struct Schelling(GridAgent{2})       # 2次元グリッド上のエージェント
    group::Int
    happy::Bool = false
end

function agent_step!(agent, model)
    # 近傍の同種割合を見て、低ければ空きセルへ移動（分居モデル）
    nearby = nearby_agents(agent, model)
    same = count(a -> a.group == agent.group, nearby)
    total = max(count(_ -> true, nearby), 1)
    agent.happy = same / total >= 0.4
    agent.happy || move_agent_single!(agent, model)
    return
end

# モデル構築・実行は AgentBasedModel(...) → run!(model, steps) で行う
```

## 7.8 結果の集計と保存

大規模シミュレーションの結果は列指向で保存すると後処理が速い。`Parquet2.jl` / `Arrow.jl` が定番です。

```julia
using DataFrames, Arrow

df = DataFrame(trial=1:n, errors=results, snr=snrs)
Arrow.write("mc_results.arrow", df)       # 高速・型保持・言語非依存
# Parquet なら Parquet2.writefile("mc_results.parquet", df)
```

---

**まとめ**: 状態は型で表し遷移は多重ディスパッチ（`if`連鎖の排除）。確率的遷移はギレスピー法（理解）/JumpProcesses（実務）、イベント駆動は ConcurrentSim、エージェント系は Agents.jl。大規模MCはスレッドごと独立RNG＋型安定なホットループで、稀少事象は重点サンプリング。再現性はカウンタベースPRNG（Random123/Philox）で担保。これがJuliaの最も光る応用領域です。
