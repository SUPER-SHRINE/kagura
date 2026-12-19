# Kagura Lean

[共通記法と基本定義](../../../specs/kagura/v1/notation.md)、[CPU](../../../specs/kagura/v1/cpu.md)、[Bus](../../../specs/kagura/v1/bus.md)を規範とする Lean の形式化です。

## 範囲

| モジュール | 内容 |
| --- | --- |
| [`Kagura.V1.Word`](Kagura/V1/Word.lean) | 符号なし整数と bit 範囲の抽出 |
| [`Kagura.V1.CPU.State`](Kagura/V1/CPU/State.lean) | `RegisterFile`、CPU状態、reset、逐次PCとregister書き込み |
| [`Kagura.V1.CPU.Encoding`](Kagura/V1/CPU/Encoding.lean) | raw field、12命令のopcode、encodingとdecoding |
| [`Kagura.V1.CPU.Common`](Kagura/V1/CPU/Common.lean) | 即値符号拡張、32-bit整数の折り返しと符号解釈、共通加算 |
| [`Kagura.V1.CPU.Transition`](Kagura/V1/CPU/Transition.lean) | §4のfault情報、実行結果、Step/Exec型と停止時保持契約 |
| [`Kagura.V1.CPU.Fetch`](Kagura/V1/CPU/Fetch.lean) | §5のPC整列検査、命令fetchとStep/Exec接続 |
| [`Kagura.V1.CPU.Invalid`](Kagura/V1/CPU/Invalid.lean) | §6の即値検査、不正命令の判定と停止 |
| [`Kagura.V1.CPU.ALU`](Kagura/V1/CPU/ALU.lean) | §§7–9の算術、比較、shift命令 |
| [`Kagura.V1.CPU.Memory`](Kagura/V1/CPU/Memory.lean) | §10のload/storeと整列検査 |
| [`Kagura.V1.CPU.Jump`](Kagura/V1/CPU/Jump.lean) | §11のJZと分岐先検査 |
| [`Kagura.V1.CPU.Execution`](Kagura/V1/CPU/Execution.lean) | §§7–12の命令dispatch、cpuStep、reset実行列 |
| [`Kagura.V1.CPU.Trace`](Kagura/V1/CPU/Trace.lean) | §13のcpuStepWithTraceと実アクセス応答に基づく順序付きbus trace |
| [`Kagura.V1.Bus`](Kagura/V1/Bus.lean) | 要求、応答、領域受理、状態遷移、幅付き値のゼロ拡張、little-endian byte 抽出と組み立て |
| [`Kagura.V1.BusTrace`](Kagura/V1/BusTrace.lean) | access応答から作る順序付きbus履歴 |
| [`Kagura.V1.RAM`](Kagura/V1/RAM.lean) | 64 KiB Test RAM の具体的な machine |
| [`Kagura.V1.Conformance.Probe`](Kagura/V1/Conformance/Probe.lean) | Test Probe A/Bで共有する状態、幅付きread/write、残数とcounter |
| [`Kagura.V1.Conformance.Reporter`](Kagura/V1/Conformance/Reporter.lean) | Reporterのregister、受理条件、STATUS値のevent分類 |
| [`Kagura.V1.Conformance.HighROM`](Kagura/V1/Conformance/HighROM.lean) | High Test ROMの通常readと上限超過時の試験用応答 |
| [`Kagura.V1.Conformance.Machine`](Kagura/V1/Conformance/Machine.lean) | 固定address map、Test RAM/deviceの合成machine、試験用接続 |
| [`Kagura.V1.Proofs.Word`](Kagura/V1/Proofs/Word.lean) | bit 抽出の算術式と値域、bit 列の存在と一意性、計算例 |
| [`Kagura.V1.Proofs.CPU.State`](Kagura/V1/Proofs/CPU/State.lean) | reset値、r0固定、register書き込み、PC整列とwraparound |
| [`Kagura.V1.Proofs.CPU.Encoding`](Kagura/V1/Proofs/CPU/Encoding.lean) | 各fieldの配置・抽出、opcode対応、命令encodingとdecodingの往復 |
| [`Kagura.V1.Proofs.CPU.Common`](Kagura/V1/Proofs/CPU/Common.lean) | 共通関数の仕様式、値域、往復性、中間折り返しと計算例 |
| [`Kagura.V1.Proofs.CPU.Transition`](Kagura/V1/Proofs/CPU/Transition.lean) | faultのhost field、結果分類、条件付き停止保持とcommitの証明・例 |
| [`Kagura.V1.Proofs.CPU.Fetch`](Kagura/V1/Proofs/CPU/Fetch.lean) | fetchの整列・応答分岐、停止保持契約の合成証明と例 |
| [`Kagura.V1.Proofs.CPU.Invalid`](Kagura/V1/Proofs/CPU/Invalid.lean) | §6の判定同値、有効命令の一意性、fetch後bus保持の証明と例 |
| [`Kagura.V1.Proofs.CPU.ALU`](Kagura/V1/Proofs/CPU/ALU.lean) | ADD/MUL commit、NANDの各bit、CMP/SHIFT全mode |
| [`Kagura.V1.Proofs.CPU.Memory`](Kagura/V1/Proofs/CPU/Memory.lean) | 幅と操作の定義域と対応、store値、整列・Bus fault、実行結果への成功値と停止情報の反映 |
| [`Kagura.V1.Proofs.CPU.Jump`](Kagura/V1/Proofs/CPU/Jump.lean) | JZの分岐先の式、相対分岐先の整列、分岐の各結果 |
| [`Kagura.V1.Proofs.CPU.Execution`](Kagura/V1/Proofs/CPU/Execution.lean) | 有効な命令語と全12命令の実行規則の一致、停止時保持、成功PC整列、試行の存在と結果 |
| [`Kagura.V1.Proofs.CPU.Trace`](Kagura/V1/Proofs/CPU/Trace.lean) | cpuStepとの結果一致、fetch/data entryの内容と順序、trace長上限、r0 loadとfault storeの例 |
| [`Kagura.V1.Proofs.Bus`](Kagura/V1/Proofs/Bus.lean) | 領域受理、状態遷移、byte 列の往復性と計算例 |
| [`Kagura.V1.Proofs.BusTrace`](Kagura/V1/Proofs/BusTrace.lean) | bus履歴の応答、state、順序と値の対応 |
| [`Kagura.V1.Proofs.RAM`](Kagura/V1/Proofs/RAM.lean) | Test RAM の読み書き、little-endian、原子性の性質 |
| [`Kagura.V1.Proofs.Conformance.Probe`](Kagura/V1/Proofs/Conformance/Probe.lean) | Probe全幅little-endian、部分更新、残数消費、counter wrap |
| [`Kagura.V1.Proofs.Conformance.Reporter`](Kagura/V1/Proofs/Conformance/Reporter.lean) | Reporter受理条件、register更新、成功STATUS writeのevent |
| [`Kagura.V1.Proofs.Conformance.HighROM`](Kagura/V1/Proofs/Conformance/HighROM.lean) | ROMの受理範囲、通常read、上限超過分類と状態保持 |
| [`Kagura.V1.Proofs.Conformance.Machine`](Kagura/V1/Proofs/Conformance/Machine.lean) | 全address map、device配線、boundary Fault、CPU/Bus合成例 |

アドレスの割当て、デバイスによる要求の受理、成功時の値と状態は `Machine` が定めます。\
`accept` は、全byteが同じ割当て領域に属することと、そのデバイスが要求全体を受理することの論理積です。

[Busの証明](Kagura/V1/Proofs/Bus.lean)は、32-bit範囲内の整数アドレスで領域IDが保たれ、同一領域条件から要求終端が上限以下になることを示します。\
[RAMの証明](Kagura/V1/Proofs/RAM.lean)では、成功した読み書きのbyteとメモリ状態の対応を幅8・16・32 bitごとに確認できます。

## 適合試験機

[`Conformance.machine`](Kagura/V1/Conformance/Machine.lean) は、既存の [Test RAM](Kagura/V1/RAM.lean) と3つのデバイスを組み合わせた `Machine Conformance.State` です。\
[試験機の証明](Kagura/V1/Proofs/Conformance/Machine.lean)では、[アドレス表](../../../specs/kagura/v1/conformance/machine.md#2-address-map)の5つの領域と未割当て範囲、各要求の受理条件と状態更新を確認できます。

`Conformance.connectedAccess` は試験用接続に要求が届いたときの応答、`access Conformance.machine` は Bus の領域検査を含む応答を表します。

- [Test Probe](Kagura/V1/Conformance/Probe.lean) の領域 A と B は読み取り残数と書き込み回数を共有
  - 読み取り残数が正なら、A から B にまたがる読み取りは試験用接続で1回分を消費し、Bus 経由では状態を保って `Fault`
- [High Test ROM](Kagura/V1/Conformance/HighROM.lean) の通常の読み取りは `0xFFFFFFFC` からの32ビットに限定
  - 上限超過時は試験用接続で読み取り値0または書き込み成功を返し、Bus 経由では `Fault` となり、どちらも状態を保持
- [Test Reporter](Kagura/V1/Conformance/Reporter.lean) は `STATUS`、`CASE_ID`、`DETAIL` への整列した32ビット書き込みを受理
  - `STATUS` への書き込み成功時にだけ、値を PASS、FAIL、無効な報告のいずれかに分類

`cpu_probe_ldw_three_cases` は、Lean の CPU モデルで `0xFFFFFFF8` に置いた `LDW`（`0x7300FFF8`）が自分自身を読み込む1ステップを扱います。\
読み取り残数が0なら命令取得で停止し、1なら取得後のデータ読み取りで停止し、2以上なら両方が成功することを Bus trace と併せて証明します。

形式化の対象は試験機のデバイス、アドレス割当て、CPU と Bus を組み合わせた1ステップです。\
個々のケースの検証、TOML の解析、runner の実行ループはこの範囲に含めていません。

## CPU

[`Kagura.V1.CPU.State`](Kagura/V1/CPU/State.lean) は[CPU仕様 §1](../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態)に沿って、独立したPCと `r0` が常に0であるregister写像を定義します。\
`ExecState` はPCが4バイト境界にある `State` の部分型で、一般の `State` は非整列PCも保持できます。\
`resetState` はPCと全registerを0にし、`sequentialPC` は次PCを32-bitで折り返します。\
[`Kagura.V1.Proofs.CPU.State`](Kagura/V1/Proofs/CPU/State.lean) ではreset値、r0固定、register書き込み、PC整列とwraparoundを証明します。

[`Kagura.V1.CPU.Encoding`](Kagura/V1/CPU/Encoding.lean) は[CPU仕様 §2](../../../specs/kagura/v1/cpu.md#2-命令encoding)の5 fieldを `W` で切り出し、12命令名のopcode表からwordを作ります。\
`decodeFields` は予約opcodeを含む任意wordのraw fieldを返し、`decode` は命令名のないopcodeを `none` にします。\
`decode` はCMPやSHIFTのimmediate妥当性を判定せず、その検査は[CPU仕様 §6](../../../specs/kagura/v1/cpu.md#6-不正命令)に定めます。\
[`Kagura.V1.Proofs.CPU.Encoding`](Kagura/V1/Proofs/CPU/Encoding.lean) は任意のwordの5 fieldが仕様のbit範囲と一致し、encodeしたwordが各fieldを配置した和になることを示します。\
packとfield抽出、opcodeの対応、名前付き命令の往復性も証明し、例で予約opcodeと構造上decodeできるCMP immediateを確認できます。

[`Kagura.V1.CPU.Common`](Kagura/V1/CPU/Common.lean) は[CPU仕様 §3](../../../specs/kagura/v1/cpu.md#3-共通関数)の `sext16`、`low32`、`signed32` と共通加算 `sourceSum` を定義します。\
`sourceSum` は仕様の `S` に対応し、`ADD` の結果とload/storeの実効アドレスを求めます。\
[`Kagura.V1.Proofs.CPU.Common`](Kagura/V1/Proofs/CPU/Common.lean) では仕様式、符号付き範囲、折り返しとの往復性、同じsource registerを指定する計算例を確認します。

[`Kagura.V1.CPU.Transition`](Kagura/V1/CPU/Transition.lean) は[CPU仕様 §4](../../../specs/kagura/v1/cpu.md#4-状態遷移)のFaultInfo、Run/Stop結果、Step/Execの型を定めます。\
`Step` は任意のCPU状態を受け取り、`Exec` はfetch済みの32-bit wordとPCが整列した `ExecState` を受け取ります。\
停止時にCPU状態、fault発生直前のbus状態、faulting PCを保つ性質は、`StepPreservesOnStop` と `ExecPreservesOnStop` の明示的な契約で表します。\
`StepPreservesOnStop` は、fetchの成否と応答後のbus状態を表す関数 `postFetch` を引数に取ります。\
この契約を満たす関数から停止時の保持性を証明します。\
任意のStep/Execが契約を満たす性質は仮定しません。\
成功時のregister書き込みとPCの同時commitも定義し、逐次PCと旧source値を使う例を示します。\
[`Kagura.V1.Proofs.CPU.Transition`](Kagura/V1/Proofs/CPU/Transition.lean) は各fault variantのhost向けfieldと幅・操作の制約を確認します。\
また、fetch前のPC整列faultとJZ分岐先のaddressを分け、停止保持契約のもとでfetch前bus状態またはfetch後bus状態が保たれる例を示します。

[`Kagura.V1.CPU.Fetch`](Kagura/V1/CPU/Fetch.lean) は[CPU仕様 §5](../../../specs/kagura/v1/cpu.md#5-命令fetch)に従い、PCが4バイト境界にないときは読み出さずに停止し、整列時にword幅のreadを行う `step` を定義します。\
読み出しに失敗すると `BusFault` で停止し、成功すると取得したwordと応答後のbus状態をそのまま `Exec` に渡します。\
`postFetch` は未整列または読み出し失敗なら `none`、成功なら `some β₁` を返す関数です。\
[`Kagura.V1.Proofs.CPU.Fetch`](Kagura/V1/Proofs/CPU/Fetch.lean) では各分岐の結果とfetch成功後のbus保持を示し、`Exec` が§4の停止時契約を満たすとき `step` もその契約を満たすことを証明します。\
例には、PCが2の場合、Test RAMの範囲外を読み出す場合、読み出しでbus状態が変わる場合があります。

[`Kagura.V1.CPU.Invalid`](Kagura/V1/CPU/Invalid.lean) は[CPU仕様 §6](../../../specs/kagura/v1/cpu.md#6-不正命令)に従い、予約opcodeと不正な `CMP`・`SHIFT` 即値を検出します。\
第2節の `decode` は命令の構造を復号し、`decodeValid` は即値の検査も通過した命令を `ValidInstruction` として返します。\
`exec` は不正命令なら `InvalidInstruction` で停止し、有効な命令は `ValidExec` 型の関数に渡します。\
[`Kagura.V1.Proofs.CPU.Invalid`](Kagura/V1/Proofs/CPU/Invalid.lean) では仕様の判定式との同値性、有効な命令の一意性、停止時にfetch後のbus状態が保たれることを証明します。

[`Kagura.V1.CPU.ALU`](Kagura/V1/CPU/ALU.lean) は[CPU仕様 §7](../../../specs/kagura/v1/cpu.md#7-算術命令)のADD、bit単位NAND、整数積の下位32 bitを定義します。\
同じmoduleの[CMP](../../../specs/kagura/v1/cpu.md#8-比較命令)は等値・符号付き・符号なし比較と結果反転を行い、[SHIFT](../../../specs/kagura/v1/cpu.md#9-shift命令)は左、論理右、算術右の各modeを表します。\
[`Kagura.V1.Proofs.CPU.ALU`](Kagura/V1/Proofs/CPU/ALU.lean) ではNANDの各bitの式、CMPの6つの有効比較結果、SHIFTの3 modeの計算式と右シフトの全bit対応を証明します。\
右シフトで空いた上位bitを論理右シフトでは0で、算術右シフトでは元の符号bitで埋めることも確認できます。

[`Kagura.V1.CPU.Memory`](Kagura/V1/CPU/Memory.lean) は[CPU仕様 §10](../../../specs/kagura/v1/cpu.md#10-loadstore命令)の6命令に対してアクセス幅、読み書き、整列検査、Bus呼び出しを定義します。\
非整列accessはBusを呼ばず、Bus faultは元のdata-access bus状態を保持します。\
load成功値は[`zeroExtend`](Kagura/V1/Bus.lean)で値を保ったまま32 bitへ広げてregisterへ書き、storeは旧 `rd` の下位幅だけをBusへ渡します。\
`AccessResult` はload値とstore結果を幅・操作ごとに型で分けます。\
通常実行とtrace付き実行は `dataAccessWith` で整列検査、要求の構築、Bus応答から実行結果への変換を共用し、通常実行は `AccessResult` だけを返します。\
[`Kagura.V1.Proofs.CPU.Memory`](Kagura/V1/Proofs/CPU/Memory.lean) は幅と操作の定義域が6命令に限られること、全幅のstore値の切り詰め、`dataAccess` が返す停止状態とfault情報の保持を証明し、byte/halfの切り詰め例を示します。

[`Kagura.V1.CPU.Jump`](Kagura/V1/CPU/Jump.lean) は[CPU仕様 §11](../../../specs/kagura/v1/cpu.md#11-jump命令)のJZを定義します。\
relative形式では逐次PC `P` を基準にし、間接形式では開始時の `R(s₂)` を基準にします。\
条件成立かつtargetが整列した場合にだけ分岐先へ進み、`P` を `rd` へ書きます。\
条件不成立では逐次PCへ進み、link registerは更新しません。\
[`Kagura.V1.Proofs.CPU.Jump`](Kagura/V1/Proofs/CPU/Jump.lean) は基準値の選択、符号付き即値の4倍、32-bitの折り返しで分岐先が定まることを示します。\
相対分岐先の整列と、条件不成立・分岐成功・非整列停止それぞれの結果を証明し、負の相対offsetの例を示します。

[`Kagura.V1.CPU.Execution`](Kagura/V1/CPU/Execution.lean) は全12命令を振り分け、`executeValid`、`cpuExec`、`cpuStep` を定義します。\
`cpuStep` は§5のfetchを含む1命令試行で、初期CPU状態は任意です。

[`cpuExec_instruction_rule`](Kagura/V1/Proofs/CPU/Execution.lean) は、有効な命令のencodingを `cpuExec` に渡すと、命令名に対応する実行結果が得られることを証明します。\
算術・比較・shiftの式は旧register値から結果を求めるため、`rd` とsourceが同じ場合にも成り立ちます。\
JZとload/storeの式は、それぞれの分岐・アクセス結果の定理へ接続できます。\
同じファイルには、Test RAMへ `STW` で書き込んだ値を、続く `LDW` で読み戻す2命令の例もあります。

[CPU仕様 §12](../../../specs/kagura/v1/cpu.md#12-初期化と実行列)の `runFromReset` は `Ready` を `some (state, bus)`、`End` を `none` で表し、index 0ではreset状態と初期busを返します。\
index `n + 1` に試行があるのは、第 `n` 試行が成功し、仕様の `K` に対応する `keepGoing n next nextBus` が真のときです。\
`attemptAt` は試行がある場合に `cpuStep` の結果を `some` に入れて返し、試行が存在しない場合に `none` を返します。\
この対応により、停止した試行や継続拒否前の最後の成功も結果として残ります。\
[`Kagura.V1.Proofs.CPU.Execution`](Kagura/V1/Proofs/CPU/Execution.lean) ではこの対応のほか、実CPUの停止時保持、成功PCと各試行の開始PCの整列、終了後の全indexが `none` になることを示します。

## Bus trace

[`Kagura.V1.BusTrace`](Kagura/V1/BusTrace.lean)は、元の`Request`と同じ`access`呼び出しの応答を`TraceEntry`に記録します。\
履歴はentryを発行順に並べたリストで、bus stateを含みません。\
[`accessWithTrace`](Kagura/V1/BusTrace.lean)は`access`を一度呼び、応答と`prior ++ [entry]`を返します。\
呼び出し元は応答を`after`へ渡してstateを進め、返された履歴を次のaccessへ渡してステップ内の順序を保ちます。

[`Kagura.V1.CPU.Trace`](Kagura/V1/CPU/Trace.lean)のcpuStepWithTraceは、1命令のExecutionResultとbus traceを組にして返します。\
第1成分は任意のCPU状態とbus状態でcpuStepに一致します。\
traceにはモデル上のfetchとdata accessの要求とその応答が入り、fetchは高々1件、整列したload/storeのdata requestも高々1件です。\
不正命令、非memory命令、JZ fault、非整列data addressではfetch entryだけが残り、非整列PCではtraceが空になります。\
これらの定義は[CPU仕様 §13](../../../specs/kagura/v1/cpu.md#13-bus-trace)に対応します。\
履歴はCPU状態とbus状態の外で定義する数学的な観測結果で、純粋な評価関数の物理的な呼び出し回数は証明の対象外です。\
製品実装での履歴の記録・保存・公開は任意です。

| `expected.bus`項目 | Lean accessor |
| --- | --- |
| `operation` | `TraceEntry.operation` |
| `address` | `TraceEntry.address` |
| `width` | `TraceEntry.width` |
| `result` | `TraceEntry.succeeded` |
| `value` | `TraceEntry.value32` |

`response = none`はfault、`some x`は成功read値、`some ()`は成功writeを表します。\
`succeeded = true`は応答が`Ok`であることを示します。\
`value32`は成功read値とwriteの試行値を、load命令と共通の `zeroExtend` で32 bitへ広げます。\
read faultでは値を返しません。\
この対応は[CPU caseのbus trace](../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)と[runnerのbus値比較](../../../specs/kagura/v1/conformance/runner-semantics.md#7-比較)に沿います。

各ステップの履歴は空のリストから始め、複数ステップの履歴は実行順に連結します。\
binaryの配置、初期状態の設定、終了後の観測は履歴に含めません。\
命令fetchは通常の32-bit readとして記録し、その後に発生するload/storeを続けて記録します。\
PCが4バイト境界にない場合、fetch前に停止するため履歴は空のままです。\
load/storeのaddressが整列していない場合はfetchの記録だけが残り、Busが要求を拒否した場合はその要求もfaultとして記録します。\
fetch後にデータアクセス要求が拒否されても、fetchで生じた状態変化を保持します。\
faultした要求はBus状態を変えず、別に保持する履歴へfault entryを追加します。\
この流れは[CPU fetch](../../../specs/kagura/v1/cpu.md#5-命令fetch)、[CPU load/store](../../../specs/kagura/v1/cpu.md#10-loadstore命令)、[Busの状態遷移](../../../specs/kagura/v1/bus.md#状態遷移と原子性)に沿います。\
[Bus履歴の証明と例](Kagura/V1/Proofs/BusTrace.lean)では、fetch が成功し、続く読み込みが失敗したときに、両方の要求が発行順に記録され、fetch 後の状態が保たれることを確認できます。

`expected.bus` を省略すると履歴の比較を行わず、空配列を指定すると履歴が空であることを確認します。\
[Kagura.V1.Proofs.CPU.Trace](Kagura/V1/Proofs/CPU/Trace.lean)は任意のmachine、CPU状態、bus状態で結果成分がcpuStepに一致することを証明します。\
load/store traceはsourceSumで求める実効address、旧rdから幅に応じて切り詰めたstore値、実read/write応答を含みます。\
整列検査、fetch fault、不正命令、非memory命令を含むtrace分岐のentry数と順序、および一命令あたりの最大2件を証明します。\
Level 3の適合試験では、adapterが実行中の実際の要求と応答を[CPU case format §8](../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace)に従って観測します。

## ビルド

形式化はLeanの標準環境でビルドでき、外部パッケージへの依存はありません。\
このディレクトリで `lake build` を実行すると、`Kagura.lean` が読み込む定義と証明をまとめて検査できます。

[CI の Lean ジョブ](../../../.github/workflows/ci.yml)は `lake build --wfail` を実行し、警告が出た場合も失敗とします。\
さらに、`Kagura.lean` が読み込む各宣言の依存先を調べ、利用する公理が `propext`、`Classical.choice`、`Quot.sound` の範囲に収まることを確認します。

Lean のファイルから次のように抽出結果と定理の公理依存を確認できます。

```lean
import Kagura
open Kagura.V1

#eval bits (0b10110110 : W 8) 5 2 (by decide) -- 13
#print axioms word_reconstruct
```
