import Kagura.V1.Conformance.HighROM

namespace Kagura.V1.Conformance.HighROM

/-- resetで4-byte ROM wordを0にする。

[High Test ROM](../../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom) -/
theorem reset_word : reset.word = (0 : W 32) := rfl

/-- ROM先頭からの通常のword readはsnapshot値を返してstateを保つ。

[High Test ROM](../../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem normal_read (state : State) :
    readSuccess 0xFFFFFFFC .word state = (state.word, state) := rfl

/-- 上限超過の判定は、整数として要求終端が32-bit空間を越えることと同値である。

[High Test ROMの試験用接続](../../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続)
[Bus「受理条件」](../../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem overrun_iff (request : Request) :
    wrapsAddressSpace request = true ↔ 2 ^ 32 < request.address.val + request.width.bytes := by
  exact decide_eq_true_iff

/-- HighROM は試験用接続を含めた応答を表す。
接続が受理するのは、ROM 先頭からの32ビット read とアドレス上限を越える要求だけである。

[High Test ROM](../../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom)
[High Test ROMの試験用接続](../../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続) -/
theorem deviceAccept_iff (request : Request) (state : State) :
    deviceAccept request state = true ↔
      request = .read 0xFFFFFFFC .word ∨
        2 ^ 32 < request.address.val + request.width.bytes := by
  cases request <;>
    simp only [deviceAccept, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
      overrun_iff, Request.read.injEq, reduceCtorEq, false_or, Fin.ext_iff]
  rfl

/-- 上限超過readは試験用接続で0を返し、ROM stateを保持する。

[High Test ROMの試験用接続](../../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続) -/
theorem overrun_read_zero (state : State) (address : W 32) (width : Width)
    (hoverrun : 2 ^ 32 < address.val + width.bytes) :
    readSuccess address width state = (0, state) := by
  have hbytes : width.bytes ≤ 4 := by cases width <;> decide
  have hnotBase : address.val ≠ 0xFFFFFFFC := by omega
  cases width <;> simp [readSuccess, hnotBase]

/-- wrapするwriteは試験用接続で成功し、ROM stateを変更しない。

[High Test ROMの試験用接続](../../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続) -/
theorem overrun_write_preserves (address : W 32) (width : Width) (value : W width.bits)
    (state : State) : writeSuccess address width value state = state := rfl

end Kagura.V1.Conformance.HighROM
