import Kagura.V1.Bus

namespace Kagura.V1
namespace RAM

/-- Test RAM の byte-addressed 状態を表す。

[Test RAM](../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram) -/
abbrev State := Nat → W 8

/-- Test RAM の byte 数は 64 KiB である。

[Test RAM](../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram) -/
def size : Nat := 65536

/-- 受理済み write の各 byte を little-endian で状態へ反映する。

[Test RAM](../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../specs/kagura/v1/bus.md#バイト順) -/
def writeMemory (a : W 32) (w : Width) (x : W w.bits) (state : State) : State :=
  fun address =>
    if h : a.val ≤ address ∧ address < a.val + w.bytes then
      byte w x ⟨address - a.val, by omega⟩
    else state address

/-- 64 KiB RAM は1つの割当て領域を持ち、read に副作用を持たない。

[Test RAM](../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「受理条件」](../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「バイト順」](../../../../../specs/kagura/v1/bus.md#バイト順) -/
def machine : Machine State where
  region := fun a => if a.val < size then some 0 else none
  deviceAccept := fun _ _ => true
  readSuccess := fun a w state =>
    (assembleBytes w (fun j => state (a.val + j.val)), state)
  writeSuccess := fun a w x state => writeMemory a w x state

end RAM
end Kagura.V1
