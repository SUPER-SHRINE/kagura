# Kagura CPU

本書ではKaguraの32-bit CPU ISAを定義する。\
memory accessは[Kagura Bus](./bus.md)に従う。

## 数式の読み方

集合、関数、式、bit範囲などの共通記法は[共通記法と基本定義](./notation.md)に従う。

## 1. アーキテクチャ状態

命令は32-bit固定長で、メモリにはlittle-endianのbyte address方式を用いる。\
命令の実行試行を開始した時点のCPU状態を $\sigma$ 、実行中の命令を指す独立したPCを $p$ 、`r0..r15`の値を表す写像を $R$ とする。

$$
\begin{aligned}
\mathcal{R} &= \{R:W_4\to W_{32}\mid R(0)=0\} \\
\mathcal{S} &= W_{32}\times\mathcal{R} \\
\mathcal{S}_{\mathrm{exec}} &= \{(p,R)\in\mathcal{S}\mid p\bmod4=0\} \\
\sigma &= (p,R)\in\mathcal{S}, \quad p\in W_{32} \\
\sigma_{\mathrm{reset}} &= (0,\ k\mapsto 0) \\
P(p) &= (p+4) \bmod 2^{32} \\
U &: \mathcal{R}\times W_4\times W_{32}\to\mathcal{R}
\end{aligned}
$$

$$
\begin{aligned}
U(R,d,x)(k) &= \begin{cases}
x & k=d \land d\ne 0 \\
R(k) & \text{otherwise}
\end{cases}
\end{aligned}
$$

$\mathcal{S}_{\mathrm{exec}}$ はPCが4-byte境界にあるCPU状態の集合である。\
$P(p)$ は逐次実行時の次のPCであり、以降は $P$ と略す。\
$\mathcal{R}$ は $R(0)=0$ を満たすregister群全体の集合、$\mathcal{S}$ はCPU状態全体の集合である。\
$U(R,d,x)(k)$ は書き込み値 $x$ を $d$ へ適用した後、register番号 $k\in W_4$ にある値を表す。

## 2. 命令encoding

```text
31         28 27        24 23        20 19        16 15               0
+------------+------------+------------+------------+------------------+
| op (4 bit) | rd (4 bit) | rs1 (4bit) | rs2 (4bit) | imm (16 bit)     |
+------------+------------+------------+------------+------------------+
```

bit番号と範囲抽出は[共通記法のビット列](./notation.md#2-ビット列)に従う。\
`rd`、`rs1`、`rs2`の各4-bit fieldは、`0..15`をregister `r0..r15`へ対応付けるselectorである。\
命令word $\mathrm{word}\in W_{32}$ のfield値は、opcode $\mathrm{op}\in W_4$、$d,s_1,s_2\in W_4$、即値 $i\in W_{16}$ である。\
$d,s_1,s_2$ は順に`rd`、`rs1`、`rs2`のfield値、$i$ は`imm`のfield値である。

$$
\begin{aligned}
\mathrm{op} &= \mathrm{word}[31:28], & d &= \mathrm{word}[27:24], & s_1 &= \mathrm{word}[23:20], \\
s_2 &= \mathrm{word}[19:16], & i &= \mathrm{word}[15:0]
\end{aligned}
$$

| opcode（4-bit 2進数） | 命令 |
| --- | --- |
| `0000` | `ADD` |
| `0001` | `NAND` |
| `0010` | `SHIFT` |
| `0011` | `MUL` |
| `0100` | `LDB` |
| `0101` | `LDH` |
| `0111` | `LDW` |
| `1000` | `STB` |
| `1001` | `STH` |
| `1011` | `STW` |
| `1100` | `JZ` |
| `1101` | `CMP` |

命令名集合 $\mathcal{I}$ は上の表にある命令名全体とし、opcode関数 $\operatorname{opcode}:\mathcal{I}\to W_4$ は表の対応を返す。\
$O=\{\operatorname{opcode}(I)\mid I\in\mathcal{I}\}\subseteq W_4$ は表にあるopcode値の集合である。\
encoding関数 $\operatorname{enc}:\mathcal{I}\times W_4\times W_4\times W_4\times W_{16}\to W_{32}$ を次で定め、$I(d,s_1,s_2,i)$ はその略記とする。

$$
\begin{aligned}
\operatorname{enc}(I,d,s_1,s_2,i)
&=\operatorname{opcode}(I)\cdot2^{28}+d\cdot2^{24} \\
&\quad+s_1\cdot2^{20}+s_2\cdot2^{16}+i
\end{aligned}
$$

各fieldのbit範囲は互いに重ならず、32 bit全体を覆う。\
表のopcodeに重複がないため、任意の $\mathrm{word}\in W_{32}$ について次が成り立つ。

$$
\begin{aligned}
&\mathrm{op}\in O \\
&\iff \exists!\,(I,d',s_1',s_2',i')\in\mathcal{I}\times W_4\times W_4\times W_4\times W_{16},\\
&\qquad \mathrm{word}=\operatorname{enc}(I,d',s_1',s_2',i')
\end{aligned}
$$

この組が存在するとき、$\operatorname{opcode}(I)=\mathrm{op}$ であり、$(d',s_1',s_2',i')=(d,s_1,s_2,i)$ が成り立つ。\
以降、$\mathrm{op},d,s_1,s_2,i$ は対象の命令wordから取り出したfield値を表す。\
source値 $\mathrm{rs}_1=R(s_1)$ と $\mathrm{rs}_2=R(s_2)$ には、命令開始時点の $R$ を用いる。\
`rd`、`rs1`、`rs2`は同じregisterを指定できる。\
代入先`rd`は $d$ が選ぶregister、storeの値`rd`は旧値 $R(d)$ である。

## 3. 共通関数

以下の関数は命令の即値、演算結果、比較に共通して用いる。\
即値 $i$ を符号拡張する関数と、整数を32-bit値に折り返す関数を定める。\
32-bit値を2の補数表現の符号付き整数として読む関数も定める。

$$
\operatorname{sext16}:W_{16}\to\mathbb{Z},
\qquad
\operatorname{low32}:\mathbb{Z}\to W_{32}
$$

$$
\begin{aligned}
\operatorname{sext16}(i) &= \begin{cases}i & i<2^{15}\\ i-2^{16} & i\ge 2^{15}\end{cases} \\
\operatorname{low32}(x) &= x \bmod 2^{32} \quad (x\in\mathbb{Z})
\end{aligned}
$$

$$
\operatorname{signed32}:W_{32}\to\mathbb{Z}
$$

$$
\operatorname{signed32}(x) =
\begin{cases}
x & x<2^{31} \\
x-2^{32} & x\ge 2^{31}
\end{cases}
$$

`ADD`とload/storeで共通の加算を行う関数 $S$ を定める。

$$
S: \mathcal{R}\times W_4\times W_4\times W_{16}\to W_{32}
$$

$$
S(R,s_1,s_2,i) = \operatorname{low32}(R(s_1)+R(s_2)+\operatorname{sext16}(i))
$$

以降、対象命令のfieldと開始時点のregister写像から求める $S(R,s_1,s_2,i)$ を $S$ と略す。

## 4. 状態遷移

CPU状態とbus状態の型は[アーキテクチャ状態](#1-アーキテクチャ状態)と[Bus契約](./bus.md#アクセス)に従う。\
faulting PCを $p\in W_{32}$、関連addressを $a\in W_{32}$、幅を $w\in\{8,16,32\}$、操作を $o\in\{\mathrm{fetch},\mathrm{load},\mathrm{store}\}$ とする。\
fetchの幅は32に限る。\
UnalignedAccessの操作はloadまたはstoreに限る。

$$
\begin{aligned}
\mathrm{FaultInfo} &::= \operatorname{InvalidInstruction}(p) \\
&\quad\mid \operatorname{UnalignedPC}(p,a) \\
&\quad\mid \operatorname{UnalignedAccess}(p,a,w,o) \\
&\quad\mid \operatorname{BusFault}(p,a,w,o)
\end{aligned}
$$

| 構築子 | fault名 | fields |
| --- | --- | --- |
| $\operatorname{InvalidInstruction}(p)$ | `INVALID_INSTRUCTION` | `faulting_pc` = $p$ |
| $\operatorname{UnalignedPC}(p,a)$ | `UNALIGNED_PC` | `faulting_pc` = $p$, `address` = $a$ |
| $\operatorname{UnalignedAccess}(p,a,w,o)$ | `UNALIGNED_ACCESS` | `faulting_pc` = $p$, `address` = $a$, `width` = $w$, `operation` = $o$ |
| $\operatorname{BusFault}(p,a,w,o)$ | `BUS_FAULT` | `faulting_pc` = $p$, `address` = $a$, `width` = $w$, `operation` = $o$ |

$\sigma,\sigma'\in\mathcal{S}$、$\beta,\beta'\in\mathcal{B}$、$f\in\mathrm{FaultInfo}$ とする。

$$
\begin{aligned}
\mathrm{RunResult} &::= \operatorname{Run}(\sigma',\beta') \\
\mathrm{StopResult} &::= \operatorname{Stop}(\sigma,\beta,f) \\
\mathrm{ExecutionResult} &= \mathrm{RunResult}\cup\mathrm{StopResult}
\end{aligned}
$$

$\operatorname{Run}(\sigma',\beta')$ は成功時の次のCPU状態とbus状態を表す。\
$\operatorname{Stop}(\sigma,\beta,f)$ は命令の実行試行を開始した時点のCPU状態 $\sigma$ とfault発生直前のbus状態 $\beta$ を保持してCPUを停止し、hostへ制御とfault情報 $f$ を返す。\
fetch前のPC整列検査で停止した場合とfetch自体が失敗した場合、$\beta$ はfetch前のbus状態である。\
fetch成功後のfaultでは、fetchの成功応答に含まれるbus状態を $\beta$ とする。

### 共通fault処理

各規則では $f$ のfaulting PCに命令開始時の $p$ を用いる。\
UnalignedPCの $a$ は、fetch前の検査では $p$、JZの分岐検査では分岐先のaddressとする。

### StepとExec

$$
\begin{aligned}
\operatorname{Step} &: \mathcal{S}\times\mathcal{B}\to\mathrm{ExecutionResult} \\
\operatorname{Exec} &: W_{32}\times\mathcal{S}_{\mathrm{exec}}\times\mathcal{B}\to\mathrm{ExecutionResult}
\end{aligned}
$$

$\operatorname{Step}(\sigma,\beta_0)$ は状態 $\sigma$ とbus状態 $\beta_0$ から始まる1命令の実行試行であり、fetchと、fetch成功後の命令実行を含む。\
$\operatorname{Exec}(\mathrm{word},\sigma,\beta_1)$ はfetch済みのwordを実行し、成功時に $\operatorname{Run}(\sigma',\beta')$、fault時に $\operatorname{Stop}(\sigma,\beta_1,f)$ を返す。\
$\beta_1$ は命令実行開始時点のbus状態であり、bus配下のmemoryとdeviceの抽象状態を含む。\
命令名を用いる $\operatorname{Exec}(I(d,s_1,s_2,i),\sigma,\beta_1)$ は、対応する $W_{32}$ encodingへの適用を表す。\
source値は旧 $R$ から読む。\
成功時は次のPCをcommitし、命令の実行規則に従ってregisterを更新する場合は、その更新も同時に行う。\
逐次実行時の次のPCは $P$ である。

## 5. 命令fetch

$\operatorname{Step}(\sigma,\beta_0)$ は[状態遷移](#4-状態遷移)で定めた1命令の実行試行である。\
$p$ は現在PC、$\beta_0$ はfetch前のbus状態である。\
PCが4-byte境界にある場合に限り、fetch応答 $q_f$ を求める。\
成功応答 $q_f=\operatorname{Ok}(\mathrm{word},\beta_1)$ に含まれる $\mathrm{word}\in W_{32}$ が取得した命令、$\beta_1$ が応答後のbus状態である。

$$
\begin{aligned}
&q_f = \operatorname{read}_{32}(p,\beta_0) \quad (p\bmod4=0) \\
&\operatorname{Step}(\sigma,\beta_0) \\
&\quad= \begin{cases}
\operatorname{Stop}(\sigma,\beta_0,\operatorname{UnalignedPC}(p,p))
& p\bmod4\ne0 \\
\operatorname{Stop}(\sigma,\beta_0,\operatorname{BusFault}(p,p,32,\mathrm{fetch}))
& p\bmod4=0 \land q_f=\operatorname{Fault} \\
\operatorname{Exec}(\mathrm{word},\sigma,\beta_1)
& p\bmod4=0 \land q_f=\operatorname{Ok}(\mathrm{word},\beta_1)
\end{cases}
\end{aligned}
$$

## 6. 不正命令

$O$ は[命令encoding](#2-命令encoding)で定義したopcode集合であり、$B_{\mathrm{CMP}}$ と $B_{\mathrm{SHIFT}}$ は以下で定義する不正な即値の集合である。\
$\mathrm{op}$ と $i$ はwordのopcodeとimmediate fieldを表す。

### 比較命令の不正な即値

`CMP`で不正となる即値の集合を $B_{\mathrm{CMP}}$ とする。

$$
B_{\mathrm{CMP}} = \{i\in W_{16}\mid i[1:0]=11_2\lor i[15:3]\ne0\}
$$

### SHIFT命令の不正な即値

`SHIFT`で不正となる即値の集合を $B_{\mathrm{SHIFT}}$ とする。

$$
B_{\mathrm{SHIFT}} = \{i\in W_{16}\mid i[15:14]=01_2\lor i[13:5]\ne0\}
$$

### 不正命令の判定

$\operatorname{Invalid}:W_{32}\to\{\mathrm{true},\mathrm{false}\}$ は命令wordが無効かを返す。

$$
\begin{aligned}
&\operatorname{Invalid}(\mathrm{word}) \\
&\iff \mathrm{op}\notin O \\
&\quad\lor (\mathrm{op}=1101_2\land i\in B_{\mathrm{CMP}}) \\
&\quad\lor (\mathrm{op}=0010_2\land i\in B_{\mathrm{SHIFT}})
\end{aligned}
$$

$$
\begin{aligned}
&\operatorname{Invalid}(\mathrm{word}) \Rightarrow \\
&\quad \operatorname{Exec}(\mathrm{word},\sigma,\beta_1) \\
&\quad = \operatorname{Stop}(\sigma,\beta_1,\operatorname{InvalidInstruction}(p))
\end{aligned}
$$

不正なopcodeまたは不正な`CMP`/`SHIFT`即値を含む命令は、命令実行時に `INVALID_INSTRUCTION` で停止する。\
$\neg\operatorname{Invalid}(\mathrm{word})$ のときは、[命令encoding](#2-命令encoding)で一意に定まる命令名 $I$ に対応する実行規則を適用する。

## 7. 算術命令

[共通記法のビット列](./notation.md#2-ビット列)に従い、32-bit値 $x$ の第 $k$ bitを $x[k]$ と書く。\
$x,y\in W_{32}$ に対する `NAND` の出力bitを、すべての $k\in\{0,\ldots,31\}$ について次のように定める。

$$
\operatorname{nand}_{32}: W_{32}\times W_{32}\to W_{32}
$$

$$
\operatorname{nand}_{32}(x,y)[k] =
\begin{cases}
0 & x[k]=1\land y[k]=1 \\
1 & \text{otherwise}
\end{cases}
$$

命令名 $I\in\{\mathrm{ADD},\mathrm{NAND},\mathrm{MUL}\}$ に対する書き込み値を $v\in W_{32}$ とする。\
`ADD`は[共通関数](#3-共通関数)で定義した $S$ を用いる。

$$
v = \begin{cases}
S & I=\mathrm{ADD} \\
\operatorname{nand}_{32}(\mathrm{rs}_1,\mathrm{rs}_2) & I=\mathrm{NAND} \\
\operatorname{low32}(\mathrm{rs}_1\cdot\mathrm{rs}_2) & I=\mathrm{MUL}
\end{cases}
$$

$$
\operatorname{Exec}(I(d,s_1,s_2,i),\sigma,\beta_1)
= \operatorname{Run}((P,U(R,d,v)),\beta_1)
$$

`NAND`と`MUL`では即値 $i$ を無視する。\
算術命令のいずれにもoverflow flagとoverflow faultはない。

## 8. 比較命令

`CMP` の即値 $i$ は、下位2 bit $i[1:0]$ で比較方法を選び、bit番号2の $i[2]$ で結果を反転するかを指定する。\
$i\in B_{\mathrm{CMP}}$ の場合は[不正命令](#6-不正命令)で定める `INVALID_INSTRUCTION` で停止する。

$i\notin B_{\mathrm{CMP}}$ の場合に限り、基本比較の真偽値 $c$ を定める。\
最初の行では2つの値が等しいかを判定し、残りの2行では左の値が右の値より小さいかを判定する。

$$
c = \begin{cases}
(\mathrm{rs}_1=\mathrm{rs}_2) & i[1:0]=00_2 \\
(\operatorname{signed32}(\mathrm{rs}_1)<\operatorname{signed32}(\mathrm{rs}_2)) & i[1:0]=01_2 \\
(\mathrm{rs}_1<\mathrm{rs}_2) & i[1:0]=10_2
\end{cases}
$$

$01_2$ では[共通関数](#3-共通関数)の $\operatorname{signed32}$ で両方の値を符号付き整数として解釈し、$10_2$ では符号なし整数のまま比較する。

反転指定を適用した真偽値を $c'$、レジスタに書き込む値を $v\in W_{32}$ とする。

$$
\begin{aligned}
c' &= \begin{cases}
c & i[2]=0 \\
\neg c & i[2]=1
\end{cases} \\
v &= \begin{cases}
1 & c' \\
0 & \neg c'
\end{cases}
\end{aligned}
$$

$$
\begin{aligned}
&i\notin B_{\mathrm{CMP}} \Rightarrow \\
&\quad \operatorname{Exec}(\operatorname{CMP}(d,s_1,s_2,i),\sigma,\beta_1)
= \operatorname{Run}((P,U(R,d,v)),\beta_1)
\end{aligned}
$$

## 9. SHIFT命令

即値 $i$ のbit範囲は[共通記法のビット列](./notation.md#2-ビット列)に従う。\
2進表記と床関数は[共通記法の数値演算](./notation.md#数値演算)に従う。

$i\in B_{\mathrm{SHIFT}}$ の場合は[不正命令](#6-不正命令)で定める `INVALID_INSTRUCTION` で停止する。

$i\notin B_{\mathrm{SHIFT}}$ の場合に限り、シフト量 $n$ と書き込み値 $v$ を次のように定める。

$$
\begin{aligned}
n &= (\mathrm{rs}_2+i[4:0])\bmod32 \\
v &= \begin{cases}
\operatorname{low32}(\mathrm{rs}_1\cdot2^n) & i[15:14]=00_2 \\
\left\lfloor\dfrac{\mathrm{rs}_1}{2^n}\right\rfloor & i[15:14]=10_2 \\
\operatorname{low32}\left(\left\lfloor\dfrac{\operatorname{signed32}(\mathrm{rs}_1)}{2^n}\right\rfloor\right)
& i[15:14]=11_2
\end{cases}
\end{aligned}
$$

シフト量 $n$ は $0$ から $31$ までとなる。\
$v$ の各行は上から順に左シフト、論理右シフト、算術右シフトに対応する。\
右シフトで空いた上位bitは、論理右シフトでは $0$ で、算術右シフトでは元の符号bitで埋める。

$$
\begin{aligned}
&i\notin B_{\mathrm{SHIFT}} \Rightarrow \\
&\quad \operatorname{Exec}(\operatorname{SHIFT}(d,s_1,s_2,i),\sigma,\beta_1)
= \operatorname{Run}((P,U(R,d,v)),\beta_1)
\end{aligned}
$$

## 10. load/store命令

### アクセス幅と操作の種別

$$
\mathcal{M}=\{\mathrm{LDB},\mathrm{LDH},\mathrm{LDW},
              \mathrm{STB},\mathrm{STH},\mathrm{STW}\}
$$

命令名 $I\in\mathcal{M}$ から、データアクセスのビット幅と読み書きの種別を次の関数で求める。

$$
\begin{aligned}
\operatorname{width} &: \mathcal{M}\to\{8,16,32\} \\
\operatorname{operation} &: \mathcal{M}\to\{\mathrm{load},\mathrm{store}\}
\end{aligned}
$$

$$
\begin{aligned}
\operatorname{width}(I) &= \begin{cases}
8 & I\in\{\mathrm{LDB},\mathrm{STB}\} \\
16 & I\in\{\mathrm{LDH},\mathrm{STH}\} \\
32 & I\in\{\mathrm{LDW},\mathrm{STW}\}
\end{cases} \\
\operatorname{operation}(I) &= \begin{cases}
\mathrm{load} & I\in\{\mathrm{LDB},\mathrm{LDH},\mathrm{LDW}\} \\
\mathrm{store} & I\in\{\mathrm{STB},\mathrm{STH},\mathrm{STW}\}
\end{cases}
\end{aligned}
$$

### データアクセス

実効アドレス $a\in W_{32}$ には[共通関数](#3-共通関数)で定義した $S$ を用いる。\
関数 $\operatorname{Access}(o,a,w,d,\sigma,\beta_1)$ は、操作 $o\in\{\mathrm{load},\mathrm{store}\}$、address $a\in W_{32}$、幅 $w\in\{8,16,32\}$、`rd`のselector $d\in W_4$、CPU状態 $\sigma\in\mathcal{S}$、bus状態 $\beta_1\in\mathcal{B}$ の6引数を受け取る。\
$C$ は整列条件であり、成立する場合に限ってデータ要求 $t$ を次の式で定める。\
この要求に対する応答 $q$ は、入力bus状態 $\beta_1$ から[Busの受理条件](./bus.md#受理条件)に従って一度だけ求める。\
成功応答には、[Busのアクセス要求と応答](./bus.md#アクセス要求と応答)で定めた $\mathrm{ReadSuccess}_w$ または $\mathrm{WriteSuccess}$ を用いる。\
停止応答は共通の $\mathrm{StopResult}$ である。

$$
\begin{aligned}
C &\iff a\bmod(w/8)=0 \\
t &= \begin{cases}
\operatorname{Read}(a,w) & o=\mathrm{load} \\
\operatorname{Write}(a,w,R(d)\bmod 2^w) & o=\mathrm{store}
\end{cases} \quad(C)
\end{aligned}
$$

$$
\begin{aligned}
\mathrm{AccessResult}(\mathrm{load},w) &= \mathrm{StopResult}\cup\mathrm{ReadSuccess}_w \\
\mathrm{AccessResult}(\mathrm{store},w) &= \mathrm{StopResult}\cup\mathrm{WriteSuccess}
\end{aligned}
$$

$$
\operatorname{Access}(o,a,w,d,\sigma,\beta_1)\in\mathrm{AccessResult}(o,w)
$$

$$
\begin{aligned}
&\operatorname{Access}(o,a,w,d,\sigma,\beta_1) \\
&\quad= \begin{cases}
\operatorname{Stop}(\sigma,\beta_1,\operatorname{UnalignedAccess}(p,a,w,o)) & \neg C \\
\operatorname{Stop}(\sigma,\beta_1,\operatorname{BusFault}(p,a,w,o)) & C\land q=\operatorname{Fault} \\
q & C\land q\ne\operatorname{Fault}
\end{cases}
\end{aligned}
$$

### 実行結果

$\operatorname{Exec}$ は、CPU状態 $\sigma\in\mathcal{S}_{\mathrm{exec}}$ とfetch成功後のbus状態 $\beta_1$ を $\operatorname{Access}$ に渡す。\
各命令 $I\in\mathcal{M}$ の操作 $o$、ビット幅 $w$、アクセス結果 $A$ を次のように定める。

$$
\begin{aligned}
o &= \operatorname{operation}(I) \\
w &= \operatorname{width}(I) \\
A &= \operatorname{Access}(o,S,w,d,\sigma,\beta_1)
\end{aligned}
$$

$A$ は一度だけ求める。\
停止時は`Access`が返した`StopResult`をそのまま使う。

成功したload応答 $A=\operatorname{Ok}(x,\beta_2)$ では $x\in W_w$ が読み込み値、$\beta_2\in\mathcal{B}$ が応答後のbus状態である。\
成功したstore応答 $A=\operatorname{Ok}(\beta_2)$ に含まれる $\beta_2$ も応答後のbus状態を表す。

$$
\begin{aligned}
&\operatorname{Exec}(I(d,s_1,s_2,i),\sigma,\beta_1) \\
&\quad= \begin{cases}
\operatorname{Run}((P,U(R,d,x)),\beta_2)
& o=\mathrm{load}\land A=\operatorname{Ok}(x,\beta_2) \\
\operatorname{Run}((P,R),\beta_2)
& o=\mathrm{store}\land A=\operatorname{Ok}(\beta_2) \\
A & \text{otherwise}
\end{cases}
\end{aligned}
$$

loadでは読み込んだ $x\in W_w$ を、値を変えずに $W_{32}$ の要素として扱うため、8 bitと16 bitの読み込みは32 bitへのゼロ拡張となる。\
$d=0$ のloadにも $\operatorname{Access}$ を適用する。\
storeは旧値 $R(d)$ の下位 $w$ bit を書き込み、成功時はregister状態を保ってPCを $P$ へ進め、bus状態を $\beta_2$ に更新する。

## 11. jump命令

条件判定の結果 $\mathrm{rs}_1=0$ のときだけ分岐し、その場合に $b,t\in W_{32}$ を定義する。\
$s_2=0$ なら $b=P$ を選び、$s_2\ne0$ なら $b=\mathrm{rs}_2$ を選ぶ。\
$s_2$ は形式を選ぶselector、$\mathrm{rs}_2$ は間接分岐の基準にする旧値である。

$$
\begin{aligned}
b &= \begin{cases}P & s_2=0\\ \mathrm{rs}_2 & \text{otherwise}\end{cases} \\
t &= \operatorname{low32}(b+4\operatorname{sext16}(i))
\end{aligned}
$$

状態が $\mathcal{S}_{\mathrm{exec}}$ に属するため $p$ と $P$ は4-byte境界にある。\
相対分岐では $b=P$ と $4\operatorname{sext16}(i)$ がともに4の倍数であり、$2^{32}$ で折り返した後も $t$ は整列する。\
分岐先の非整列による停止は間接分岐に限る。

$$
\begin{aligned}
&\operatorname{Exec}(\operatorname{JZ}(d,s_1,s_2,i),\sigma,\beta_1) \\
&\quad= \begin{cases}
\operatorname{Run}((P,R),\beta_1) & \mathrm{rs}_1\ne0 \\
\operatorname{Stop}(\sigma,\beta_1,\operatorname{UnalignedPC}(p,t))
& \mathrm{rs}_1=0\land t\bmod4\ne0 \\
\operatorname{Run}((t,U(R,d,P)),\beta_1)
& \mathrm{rs}_1=0\land t\bmod4=0
\end{cases}
\end{aligned}
$$

分岐しない場合は $P$ をPCへ設定し、分岐成功時は $t$ をPCへ設定して $P$ を $d$ が選ぶregisterへ書く。\
$d=0$ の場合、[アーキテクチャ状態](#1-アーキテクチャ状態)の $U$ によりregisterへの書き込みは行わない。

## 12. 初期化と実行列

実行列の番号 $n\in\{0,1,2,\ldots\}$ は0から始める。\
$A_n$ は第 $n$ 試行の開始状態を表し、試行が存在するときは $\operatorname{Ready}(\sigma^{(n)},\beta^{(n)})$、試行が存在しないときは $\operatorname{End}$ とする。\
$\operatorname{Ready}$ の引数 $\sigma^{(n)}$ と $\beta^{(n)}$ は、その試行の開始時点のCPU状態とbus状態である。\
最初の試行はCPU reset状態と対象machineの初期bus状態 $\beta_{\mathrm{init}}$ から始める。

$$
A_0 = \operatorname{Ready}(\sigma_{\mathrm{reset}},\beta_{\mathrm{init}})
$$

$K$ は試行が成功した命令境界で、hostまたはmachineが成功後の状態から続行を許可するかを返す。

$$
K:\{0,1,2,\ldots\}\times\mathcal{S}\times\mathcal{B}\to\{\mathrm{true},\mathrm{false}\}
$$

$A_n=\operatorname{Ready}(\sigma^{(n)},\beta^{(n)})$ のとき、その試行の実行結果 $e_n$ と次の開始状態を次のように定める。

$$
\begin{aligned}
e_n &= \operatorname{Step}(\sigma^{(n)},\beta^{(n)}) \\
A_{n+1} &= \begin{cases}
\operatorname{Ready}(\sigma',\beta') & e_n=\operatorname{Run}(\sigma',\beta')\land K(n,\sigma',\beta') \\
\operatorname{End} & e_n=\operatorname{Run}(\sigma',\beta')\land \neg K(n,\sigma',\beta') \\
\operatorname{End} & e_n=\operatorname{Stop}(\sigma,\beta,f)
\end{cases}
\end{aligned}
$$

続行を許可しない場合も、第 $n$ 試行の結果は $\operatorname{Run}(\sigma',\beta')$ である。\
$\operatorname{Stop}(\sigma,\beta,f)$ は存在する試行の停止結果を表す。\
$A_n=\operatorname{End}$ のときは第 $n$ 試行の結果が存在せず、後続も次の規則に従う。

$$
A_n=\operatorname{End}\Rightarrow A_{n+1}=\operatorname{End}
$$

単独で評価する $\operatorname{Step}$ は初期状態を仮定せず、任意の $\sigma\in\mathcal{S}$ を受け取る。

## 13. Bus trace

本節は1命令のbus access列を数学的に観測する関数を定める。\
CPU状態を $\sigma=(p,R)\in\mathcal{S}$、初期bus状態を $\beta_0\in\mathcal{B}$ とする。\
TraceEntryは要求 $t$ と観測応答 $r$ の組 $(t,r)$ である。\
要求 $t$ と応答 $q$ は[Busのアクセス要求と応答](./bus.md#アクセス要求と応答)に従う。\
entry $\operatorname{traceEntry}(t,q)$ を次の表で定める。

| 要求 $t$ | Bus応答 $q$ | 観測entry $(t,r)$ |
| --- | --- | --- |
| $\operatorname{Read}(a,w)$ | $\operatorname{Ok}(x,\beta')$ | $(\operatorname{Read}(a,w),\operatorname{Ok}(x))$ |
| $\operatorname{Read}(a,w)$ | $\operatorname{Fault}$ | $(\operatorname{Read}(a,w),\operatorname{Fault})$ |
| $\operatorname{Write}(a,w,x)$ | $\operatorname{Ok}(\beta')$ | $(\operatorname{Write}(a,w,x),\operatorname{Ok})$ |
| $\operatorname{Write}(a,w,x)$ | $\operatorname{Fault}$ | $(\operatorname{Write}(a,w,x),\operatorname{Fault})$ |

成功したread entryは応答値 $x$ を含み、faultしたread entryは値を含まない。\
write entryはfault時にも要求値 $x$ を保持する。

BusTraceはTraceEntryの有限列全体の集合である。\
ここで $[]$ は空列、$[x]$ は1件の列、$\mathbin{++}$ は左列の後ろに右列を並べる連結を表す。

$$
\mathrm{BusTrace}=\mathrm{TraceEntry}^{*}
$$

$$
\operatorname{StepWithTrace}:\mathcal{S}\times\mathcal{B}\to
  \mathrm{ExecutionResult}\times\mathrm{BusTrace}
$$

PCが整列している場合、[命令fetch](#5-命令fetch)で得た応答を $q_f$ とし、fetchの1件だけからなる列を $T_f$ とする。

$$
\displaystyle T_f=\left[\operatorname{traceEntry}(\operatorname{Read}(p,32),q_f)\right]
$$

fetchが成功し $q_f=\operatorname{Ok}(\mathrm{word},\beta_1)$ となったとき、命令実行中の履歴を $\tau_{\mathrm{exec}}$ とする。\
不正命令またはload/store以外の命令では $\tau_{\mathrm{exec}}=[]$ とする。\
これには分岐先が非整列のJZも含まれる。\
有効なload/store命令 $I$ の実効address $a=S(R,s_1,s_2,i)$、幅 $w=\operatorname{width}(I)$、操作 $o=\operatorname{operation}(I)$、整列条件 $C$ は[load/store命令](#10-loadstore命令)に従う。

$C$ が成立する場合は、同節のデータアクセスで定めた要求 $t$ と、その要求に対して $\beta_1$ から得た応答 $q$ をentryに使う。

$$
\tau_{\mathrm{exec}}=
\begin{cases}
\left[\operatorname{traceEntry}(t,q)\right] & C \\
\left[\,\right] & \neg C
\end{cases}
$$

$d=0$ のloadでも整列したread requestのentryを作る。

1命令の試行で観測する履歴 $\tau$ を次のように定める。

$$
\tau =
\begin{cases}
[] & p\bmod4\ne0 \\
T_f
  & p\bmod4=0\land q_f=\operatorname{Fault} \\
T_f\mathbin{++}\tau_{\mathrm{exec}}
  & p\bmod4=0\land q_f=\operatorname{Ok}(\mathrm{word},\beta_1)
\end{cases}
$$

$$
\operatorname{StepWithTrace}(\sigma,\beta_0)
  =(\operatorname{Step}(\sigma,\beta_0),\tau)
$$

各Stepのtraceは空列から始める。\
複数の命令試行を観測する場合、その各traceを試行順に連結する。\
各entryには、その要求に対してCPUが受け取った応答を用いる。\
履歴の構成によって追加のbus accessは発生しない。

履歴はCPU状態やbus状態の外で定義する数学的な観測結果である。\
製品実装は、履歴を記録・保存するかどうか、保持期間、外部へ公開するかどうかとその方法を自由に選べる。
