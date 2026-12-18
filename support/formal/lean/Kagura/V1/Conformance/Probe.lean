import Kagura.V1.Bus

namespace Kagura.V1.Conformance.Probe

/-- 領域A/Bで共有するProbeのsnapshot state。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe) -/
structure State where
  data0 : W 32
  data1 : W 32
  remainingReads : W 32
  writeCount : W 32
  deriving DecidableEq, Repr

/-- reset直後のdata、残り読出し回数、書込み回数を定める。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe) -/
def reset : State :=
  ⟨0, 0, ⟨8, by decide⟩, 0⟩

/-- 32-bit data fieldからlittle-endianの1 byteを取り出す。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
def wordByte (value : W 32) (offset : Nat) : W 8 :=
  if h : offset < 4 then byte .word value ⟨offset, h⟩ else 0

/-- 8-byte snapshotからoffsetで指定したbyteを読む。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
def byteAt (state : State) (offset : Nat) : W 8 :=
  if offset < 4 then wordByte state.data0 offset
  else wordByte state.data1 (offset - 4)

/-- Probeの連続byteから幅付き値をlittle-endianで組み立てる。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
def readValue (state : State) (offset : Nat) (width : Width) : W width.bits :=
  assembleBytes width (fun j => byteAt state (offset + j.val))

/-- 要求範囲内では書込値のbyteを用い、それ以外では元のsnapshot byteを保つ。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
def modifiedByte (state : State) (offset : Nat) (width : Width)
    (value : W width.bits) (index : Nat) : W 8 :=
  if h : offset ≤ index ∧ index < offset + width.bytes then
    byte width value ⟨index - offset, by omega⟩
  else byteAt state index

/-- 指定範囲のbyteをlittle-endian書込値で置換し、他のbyteを保つ。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
def writeValue (state : State) (offset : Nat) (width : Width) (value : W width.bits) : State :=
  let b := modifiedByte state offset width value
  { state with
    data0 := assembleBytes .word (fun j => b j.val)
    data1 := assembleBytes .word (fun j => b (4 + j.val)) }

/-- 成功した1回の読出しを残り回数に反映する。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe) -/
def consumeRead (state : State) : State :=
  { state with remainingReads := ⟨state.remainingReads.val - 1,
    Nat.lt_of_le_of_lt (Nat.sub_le _ _) state.remainingReads.isLt⟩ }

/-- 成功した1回の書込みを32-bit wraparoundで計数する。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe) -/
def countWrite (state : State) : State :=
  { state with writeCount := ⟨(state.writeCount.val + 1) % 2 ^ 32,
    Nat.mod_lt _ (by decide)⟩ }

/-- 要求全体がProbeの連続8-byte範囲に収まるかを判定する。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
def containsRequest (request : Request) : Bool :=
  request.address.val ≥ 0xFFFFFFF4 && request.endAddress ≤ 0xFFFFFFFC

/-- Probeの読み取り成功時の値と次状態を求める。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
def readSuccess (address : W 32) (width : Width) (state : State) :
    W width.bits × State :=
  let offset := address.val - 0xFFFFFFF4
  (readValue state offset width, consumeRead state)

/-- Probeの書き込み成功時の次状態を求める。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
def writeSuccess (address : W 32) (width : Width) (value : W width.bits)
    (state : State) : State :=
  countWrite (writeValue state (address.val - 0xFFFFFFF4) width value)

/-- device単体の受理条件。試験用接続ではA/Bをまたぐ要求もここで受理できる。

[Test Probe](../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
def deviceAccept (request : Request) (state : State) : Bool :=
  containsRequest request &&
    match request with
    | .read _ _ => decide (state.remainingReads.val > 0)
    | .write _ _ _ => true

end Kagura.V1.Conformance.Probe
