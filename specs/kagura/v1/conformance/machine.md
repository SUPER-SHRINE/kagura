# Kagura適合試験machine

## 1. 目的

Conformance Test Machineは、適合試験におけるaddress mapとdeviceの動作を定義し、test binaryに再現可能なbus環境を提供する固定profileである。\
CPUとbusの動作は[CPU ISA](../cpu.md)と[Bus契約](../bus.md)に従い、本profileはrunner adapterが構成する試験環境に適用する。

## 2. address map

| address範囲 | device |
| --- | --- |
| `0x00000000..0x0000FFFF` | Test RAM、64 KiB |
| `0xFFFFF000..0xFFFFF00F` | Test Reporter |
| `0xFFFFFFF4..0xFFFFFFF7` | [Test Probe](#9-test-probe)の領域A（offset `0..3`） |
| `0xFFFFFFF8..0xFFFFFFFB` | Test Probeの領域B（offset `4..7`） |
| `0xFFFFFFFC..0xFFFFFFFF` | High Test ROM、4 byte |
| その他 | unmapped |

表の各割当て範囲は、[Bus契約](../bus.md#受理条件)上の異なる割当て領域である。\
未割当てbyteを含む要求や、領域AからB、領域BからHigh Test ROMのように異なる領域にまたがる要求は、同契約に従って要求全体が`Fault`となり、状態を保持する。

## 3. Test RAM

- Test RAMは64 KiBのbyte-addressed memoryとする
- accessの全byteがrange内に収まる8-bit、16-bit、32-bitの読み込みと書き込みを、開始addressのalignmentによらず受理する
- 複数byteの値の表現は[Bus契約](../bus.md#アクセス)に従う
- range外へ一部でもはみ出すaccessはfaultし、memoryを変更しない
- setup完了時に指定されていないbyteは`0`とする
- hostによるbinary loadとinitial memory patchはCPU実行ではなく、bus traceにも記録しない

CPUが要求するalignmentは[CPU ISA](../cpu.md)が検査する。

## 4. High Test ROM

High Test ROMは、最上位addressにおけるPC/link wrapを検査する4-byte read-only deviceである。

全byteがHigh Test ROMの領域内に収まる要求には、次の規則を適用する。

- `0xFFFFFFFC`への32-bit readは、命令fetchとデータreadのいずれでも`word`を返す
- 8-bitと16-bitのread、およびすべてのwriteは`Fault`を返す
- 成否にかかわらず`word`を保持する

device snapshotの`word`は、この4 byteを[Bus契約のlittle-endian表現](../bus.md#バイト順)で解釈した32-bit値で、reset値は`0`とする。

### High Test ROMの試験用接続

開始address $a$ がHigh Test ROM内にあり、幅 $w$ bitの元の要求について整数の加算で $a+w/8>2^{32}$ が成立する場合に、次の接続規則を適用する。\
候補busからその要求を受け取った試験用の接続部分は、High Test ROMへ転送せず、readには値`0`を添えて、writeには値を付けずに成功を返す。\
この応答はHigh Test ROMや低位のTest RAMを含むmachine状態を保持する。\
同じ要求に対する候補busの適合応答は、[Bus契約](../bus.md#受理条件)に従い副作用のない`Fault`である。

| 元の要求 | 試験用の接続部分に届いた場合の応答 | Bus契約上の応答 |
| --- | --- | --- |
| `0xFFFFFFFC`からの32-bit read | 成功（値は`word`） | 成功（値は`word`） |
| `0xFFFFFFFC`または`0xFFFFFFFE`からの16-bit read | `Fault` | `Fault` |
| `0xFFFFFFFE`からの32-bit read | 成功（値は`0`） | `Fault` |
| `0xFFFFFFFE`からの32-bit write | 成功 | `Fault` |

この応答規則は適合試験の接続部分にのみ適用する。\
候補busの内部構成やdeviceの呼び出し方は実装が選べる。

## 5. Test Reporter

Test Reporterはguest-driven caseの終了を通知するwrite-only deviceである。

| address | register | 意味 |
| --- | --- | --- |
| `0xFFFFF000` | `STATUS` | `1 = PASS`、`2 = FAIL` |
| `0xFFFFF004` | `CASE_ID` | caseが任意に使用する32-bit ID |
| `0xFFFFF008` | `DETAIL` | caseが任意に使用する32-bit detail |
| `0xFFFFF00C` | `RESERVED` | 予約領域 |

Reporterの規則:

- reset時の全register値を`0`とする
- aligned 32-bit writeだけを受理する
- read、8-bit write、16-bit write、unaligned write、`RESERVED`へのwriteはfaultする
- `CASE_ID`と`DETAIL`への成功writeでは値を保存する
- `STATUS`への成功writeでは値を保存し、その命令のcommit後にReporter terminationを成立させる
- `STATUS`の値`1`はPASS、`2`はFAILとし、それ以外の値によるterminationはinvalid reportとしてcaseを失敗させる
- faultしたReporter accessではregister値を変更しない
- runnerはsetup時にReporterの各registerを任意の32-bit値に設定し、termination後に副作用なしでsnapshotできなければならず、このhost操作はbus transactionではない

Reporterの使用自体はKagura適合条件ではない。\
Reporter accessに使う命令も通常のKagura命令として実行されるため、その命令が不正ならcaseは成功しない。

## 6. device状態

Case TOMLのdevice snapshotで使用するdevice IDを次に示す。

| ID | state field |
| --- | --- |
| `reporter` | `status`, `case_id`, `detail`, `reserved` |
| `probe` | `data0`, `data1`, `remaining_reads`, `write_count` |
| `high-rom` | `word` |

CPU caseとBus caseの`initial.devices`および`expected.devices`の各entryは、指定deviceの全state fieldを正確に1回ずつ含める。\
device IDは各list内で一意とし、runnerは未知のdevice ID、未知・欠落・重複したstate field、重複device IDをsuite errorとして拒否する。\
device snapshotのsetupとinspectionはbus traceに含めない。

## 7. CPU起動時状態

CPU resetは[CPU ISAのアーキテクチャ状態](../cpu.md#1-アーキテクチャ状態)に従う。\
resetと初期値注入の順序は[runnerのsetup順序](./runner-semantics.md#4-setup順序)、注入できるfieldとlevelは[CPU caseの初期状態](./case-format.md#4-初期状態)で定義する。

## 8. 実行境界

1 stepは、現在のPCにある命令をfetchし、成功した場合にその命令のstate transitionをcommitする1回の試行である。

retired countとterminationの判定順序は[runnerのstep実行loop](./runner-semantics.md#5-step実行loop)に従う。\
setupと結果観測は命令の実行試行ではなく、retired countにもbus traceにも含めない。

## 9. Test Probe

単一のTest Probeが持つ連続した8 byteの前半と後半は、それぞれ[address map](#2-address-map)の領域AとBに対応する。\
読み込みの残り回数と書き込み回数は両領域で共通である。\
`data0`はoffset `0..3`、`data1`はoffset `4..7`の4 byteを、それぞれ[Bus契約のlittle-endian表現](../bus.md#バイト順)で解釈した値とする。\
`data0`、`data1`、`remaining_reads`、`write_count`はいずれも符号なし32-bit値で、reset値は順に`0`、`0`、`8`、`0`である。

全byteが領域Aまたは領域Bの一方に収まる8-bit、16-bit、32-bitの要求には、非整列の場合も含め、次の規則を適用する。

- readは`remaining_reads`が正の場合に成功し、対象byteの値をlittle-endianで返して`remaining_reads`を1減らす
- `remaining_reads`が`0`の場合のreadは`Fault`を返す
- 命令fetchとデータreadには同じ処理を適用する
- writeは`remaining_reads`の値によらず成功し、対象byteだけをlittle-endianで更新する
- 成功したwriteごとに、同じ値を書き込んだ場合も含めて`write_count`を1増やし、`0xFFFFFFFF`の次は`0`とする
- 成功時は規則で更新するfield以外を保持し、`Fault`時は要求直前の状態を保持する

hostによる初期状態の設定とsnapshotの取得は、読み書きの副作用を伴わない[device状態の操作](#6-device状態)とする。

### Test Probeの試験用接続

候補busに接続するTest Probeは、領域AとBを連続する8 byteとして扱う。\
候補busから元の要求を受け取った場合、要求がoffset `0..7`に収まれば、AとBの境界にかかわらず上記の読み書きの規則を要求全体に一度適用する。

例えば`remaining_reads`が正のとき、`0xFFFFFFF6`からの32-bit readがTest Probeに届くと、offset `2..5`の値を返して`remaining_reads`を1減らす。\
同じ要求を受けた候補busの適合応答は、2つの割当て領域にまたがるため、副作用のない`Fault`である。\
候補busは[Bus契約の原子性](../bus.md#状態遷移と原子性)に従い、要求全体を一度の操作として処理する。
