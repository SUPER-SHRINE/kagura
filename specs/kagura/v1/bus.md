# Kagura Bus

本書はmachineが提供する抽象bus状態とアクセスの契約を定める。\
address mapは各machineが定義する。\
以下ではmachine $M$ を固定し、集合と関数の添字 $M$ を省略する。

## アクセス

本節の集合、関数、bit範囲の記法は[共通記法と基本定義](./notation.md)に従う。\
machine $M$ のbus状態の集合を $\mathcal{B}$、bus配下のmemoryとdeviceを含む状態を $\beta,\beta'\in\mathcal{B}$ とする。

### アクセス要求と応答

$$
\begin{aligned}
a&\in W_{32},\quad w\in\{8,16,32\} \\
\mathrm{AccessRequest} &::= \operatorname{Read}(a,w) \\
&\quad\mid \operatorname{Write}(a,w,x),\quad x\in W_w
\end{aligned}
$$

アクセス幅 $w$ はbit数で表し、アクセス長を $w/8$ byteとする。\
先頭address $a$ は32-bitのbyte address、読み書きする値 $x$ は幅 $w$ の符号なし値である。\
$0\le j<w/8$ を満たす整数 $j$ について、第 $j$ byteのaddress $a+j$ は整数の加算で求める。

$$
\begin{aligned}
\mathrm{ReadSuccess}_w &::= \operatorname{Ok}(x,\beta'),\quad x\in W_w,\ \beta'\in\mathcal{B} \\
\mathrm{WriteSuccess} &::= \operatorname{Ok}(\beta'),\quad \beta'\in\mathcal{B} \\
\mathrm{ReadResult}_w &= \mathrm{ReadSuccess}_w\cup\{\operatorname{Fault}\} \\
\mathrm{WriteResult} &= \mathrm{WriteSuccess}\cup\{\operatorname{Fault}\}
\end{aligned}
$$

$$
\begin{aligned}
\operatorname{read}_w &: W_{32}\times\mathcal{B}\to\mathrm{ReadResult}_w \\
\operatorname{write}_w &: W_{32}\times W_w\times\mathcal{B}\to\mathrm{WriteResult}
\end{aligned}
$$

### 受理条件

$$
\operatorname{accept}:\mathrm{AccessRequest}\times\mathcal{B}\to\{\mathrm{true},\mathrm{false}\}
$$

$t\in\mathrm{AccessRequest}$ は1件の読み込みまたは書き込み要求である。\
割当て領域の識別子の集合を $\mathcal{D}$ とし、$\mathrm{unmapped}\notin\mathcal{D}$ とする。\
割当て領域map $\operatorname{region}:\mathbb{Z}\to\mathcal{D}\cup\{\mathrm{unmapped}\}$ は、割当てbyte addressに属する領域の識別子を返し、未割当addressと32-bit address空間外の整数には $\mathrm{unmapped}$ を返す。\
異なる割当て領域には異なる識別子を割り当て、同じdeviceに属する隣接領域も区別する。\
要求 $t$ の先頭addressを $a$、幅を $w$ とする。\
全byteが同じ割当て領域に属するとき、$\operatorname{deviceAccept}(t,\beta)$ は対象deviceが存在し、bus状態 $\beta$ で要求全体を受理するかを表す。\
それ以外の場合、$\operatorname{deviceAccept}(t,\beta)$ は任意の真偽値を取る。

$$
\begin{aligned}
J_w &= \{j\in\mathbb{Z}\mid 0\le j<w/8\} \\
\operatorname{accept}(t,\beta)=\mathrm{true} &\iff
  \bigl(\exists r\in\mathcal{D},\ \forall j\in J_w,\ \operatorname{region}(a+j)=r\bigr) \\
&\quad\land\operatorname{deviceAccept}(t,\beta)
\end{aligned}
$$

各byte address $a+j$ は整数として評価する。\
どのアクセス幅でも $w/8\ge1$ なので、最終byteの位置 $j_{\mathrm{last}}=w/8-1$ は $J_w$ に属する。\
全byteが同じ割当て領域に属する場合、最終byteが割当て済みであることから次が成り立つ。

$$
\operatorname{region}(a+j_{\mathrm{last}})\in\mathcal{D}
\ \Rightarrow\ a+j_{\mathrm{last}}<2^{32}
$$

$$
a+j_{\mathrm{last}}<2^{32}
\ \iff\ a+w/8\le2^{32}
$$

要求が未割当byteを含む場合、複数の割当て領域にまたがる場合、または $a+w/8>2^{32}$ の場合、$\operatorname{accept}(t,\beta)$ は $\mathrm{false}$ となる。\
上限を越える読み書き全体は $\mathrm{Fault}$ となり、memoryとdeviceの状態を保持する。\
上限ちょうどで終わる要求や非整列の要求にも、同じ割当てとdeviceの条件を適用する。

要求 $t$ に対する応答 $q$ を次のように一度求める。

$$
q = \begin{cases}
\operatorname{read}_w(a,\beta) & t=\operatorname{Read}(a,w) \\
\operatorname{write}_w(a,x,\beta) & t=\operatorname{Write}(a,w,x)
\end{cases}
$$

$$
q=\operatorname{Fault} \iff \neg\operatorname{accept}(t,\beta)
$$

受理された要求は成功応答を返し、その値と更新後のbus状態はmachineとdeviceの動作で定まる。

### 状態遷移と原子性

$$
\operatorname{after}_w:\mathcal{B}\times(\mathrm{ReadResult}_w\cup\mathrm{WriteResult})\to\mathcal{B}
$$

$$
\begin{aligned}
\operatorname{after}_w(\beta,q) &= \begin{cases}
\beta' & q=\operatorname{Ok}(x,\beta') \\
\beta' & q=\operatorname{Ok}(\beta') \\
\beta & q=\operatorname{Fault}
\end{cases}
\end{aligned}
$$

$\operatorname{after}_w(\beta,q)$ は、幅 $w$ の応答 $q$ を適用した後のbus状態である。\
受理条件、各byteのaddress、応答後状態は $\operatorname{read}_w$ と $\operatorname{write}_w$ が満たす契約であり、それらを評価しても追加のbus accessは発生しない。\
各要求は一度のbus操作で処理し、複数byte要求を複数のbyte要求に分割しない。\
成功したwriteは要求全体をcommitする。\
成功したreadは状態を変更してもよい。\
Faultを返すreadまたはwriteは状態に副作用を残さない。

### バイト順

複数byte値はlittle-endianで表す。\
幅 $w$ の値 $x$ について、先頭addressから $j$ byte目に対応する値 $b_j\in W_8$ を次のように定める。\
bit範囲は[共通記法のビット列](./notation.md#2-ビット列)に従う。

$$
b_j = \operatorname{byte}_w(x,j) = x[8j+7:8j]
\qquad (j\in\mathbb{Z},\ 0\le j<w/8)
$$

各byte値から元の値 $x$ を復元する式は次のとおりである。

$$
x=\sum_{j=0}^{w/8-1} b_j\cdot2^{8j}
$$

この対応は、1件の要求が読み書きする幅 $w$ の値と、その値を構成するbyteに適用する。\
readの成功値とwrite値はいずれも同じ順序で各byteに対応する。
