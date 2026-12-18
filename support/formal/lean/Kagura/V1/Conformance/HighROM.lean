import Kagura.V1.Bus

namespace Kagura.V1.Conformance.HighROM

/-- 32-bit address空間の最上位にあるread-only Test ROMの4-byte snapshot。

[High Test ROM](../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom) -/
structure State where
  word : W 32
  deriving DecidableEq, Repr

/-- High Test ROMのreset word。

[High Test ROM](../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom) -/
def reset : State := ⟨0⟩

/-- 要求の終端が`2^32`を越えるか判定する。
要求幅は最大4 byteなので、上限を越える要求は必ず末尾4 byteのHigh Test ROM内から始まる。

[High Test ROMの試験用接続](../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続)
[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
def wrapsAddressSpace (request : Request) : Bool :=
  request.endAddress > 2 ^ 32

/-- 通常アクセスではROM先頭からの32-bit readだけを受理する。上限超過は試験用接続に委ねる。

[High Test ROM](../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom)
[Bus「受理条件」](../../../../../../specs/kagura/v1/bus.md#受理条件) -/
def deviceAccept (request : Request) (_state : State) : Bool :=
  match request with
  | .read address width =>
      (address.val = 0xFFFFFFFC && width = .word) || wrapsAddressSpace request
  | .write _ _ _ => wrapsAddressSpace request

/-- 受理済みreadは、通常の32-bit readで保存値を、上限超過の試験用接続で0を返してstateを保持する。

[High Test ROM](../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom)
[Bus「バイト順」](../../../../../../specs/kagura/v1/bus.md#バイト順) -/
def readSuccess (address : W 32) (width : Width) (state : State) :
    W width.bits × State :=
  match width with
  | .word => (if address.val = 0xFFFFFFFC then state.word else 0, state)
  | .byte | .half => (0, state)

/-- writeによるROM snapshotの変更は行わない。

[High Test ROM](../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom) -/
def writeSuccess (_address : W 32) (width : Width) (_value : W width.bits) (state : State) : State :=
  state

end Kagura.V1.Conformance.HighROM
