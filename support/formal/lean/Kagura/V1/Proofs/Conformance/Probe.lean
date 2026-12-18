import Kagura.V1.Conformance.Probe
import Kagura.V1.Proofs.Bus

namespace Kagura.V1.Conformance.Probe

/-- reset snapshotが規範のdata、残り回数、counter値と一致する。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe) -/
theorem reset_fields :
    reset.data0 = (0 : W 32) ∧ reset.data1 = (0 : W 32) ∧
      reset.remainingReads = (8 : W 32) ∧ reset.writeCount = (0 : W 32) := by
  exact ⟨rfl, rfl, rfl, rfl⟩

/-- 再構成した2つのwordの各byteが、指定位置の更新結果と一致する。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
private theorem byteAt_writeValue (state : State) (offset index : Nat) (width : Width)
    (value : W width.bits) (hi : index < 8) :
    byteAt (writeValue state offset width value) index = modifiedByte state offset width value index := by
  by_cases h : index < 4
  · simp [byteAt, h, wordByte, writeValue, byte_assembleBytes]
  · have hsub : index - 4 < 4 := by omega
    simp [byteAt, h, wordByte, writeValue, hsub, byte_assembleBytes,
      Nat.add_sub_of_le (Nat.le_of_not_gt h)]

/-- 要求範囲内の各byteは書込値のlittle-endian抽出結果になる。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem writeValue_byte (state : State) (offset : Nat) (width : Width)
    (value : W width.bits) (hfits : offset + width.bytes ≤ 8) (j : Fin width.bytes) :
    byteAt (writeValue state offset width value) (offset + j.val) = byte width value j := by
  rw [byteAt_writeValue _ _ _ _ _ (by omega)]
  simp [modifiedByte, j.isLt]

/-- Probe writeの要求範囲外にあるすべてのbyteは保持される。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「状態遷移と原子性」](../../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem writeValue_outside (state : State) (offset index : Nat) (width : Width)
    (value : W width.bits) (hindex : index < 8)
    (houtside : index < offset ∨ offset + width.bytes ≤ index) :
    byteAt (writeValue state offset width value) index = byteAt state index := by
  rw [byteAt_writeValue _ _ _ _ _ hindex]
  exact dite_eq_right (by omega)

/-- Probe readは任意のbyte範囲をlittle-endianで組み立てる。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem readValue_byte (state : State) (offset : Nat) (width : Width)
    (j : Fin width.bytes) :
    byte width (readValue state offset width) j = byteAt state (offset + j.val) := by
  exact byte_assembleBytes width (fun j => byteAt state (offset + j.val)) j

/-- 非整列32-bit readの例で2つのsnapshot wordにまたがる値を確認する。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
example :
    readValue
      ⟨⟨0x44332211, by decide⟩, ⟨0x88776655, by decide⟩, 8, 0⟩
      1 .word = ⟨0x55443322, by decide⟩ := by
  rfl

/-- 非整列offsetへのwrite後に同じ幅を読むと元の値が戻る。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem readValue_after_writeValue (state : State) (offset : Nat) (width : Width)
    (value : W width.bits) (hfits : offset + width.bytes ≤ 8) :
    readValue (writeValue state offset width value) offset width = value := by
  unfold readValue
  refine Eq.trans ?_ (assembleBytes_byte width value)
  congr 1
  funext j
  exact writeValue_byte state offset width value hfits j

/-- offset 0と4からの32-bit readはそれぞれsnapshotのdata0とdata1に一致する。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem readValue_data_words (state : State) :
    readValue state 0 .word = state.data0 ∧ readValue state 4 .word = state.data1 := by
  rw [← assembleBytes_byte .word state.data0, ← assembleBytes_byte .word state.data1]
  unfold readValue
  constructor <;> congr 1 <;> funext j
  all_goals
    have hj : j.val < 4 := j.isLt
    simp [byteAt, wordByte, hj, show ¬ 4 + j.val < 4 by omega]

/-- offset 3からのhalfword writeは2つのsnapshot wordをbyte単位で更新する。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem halfWrite_across_data_words (state : State) (value : W 16) :
    byteAt (writeValue state 3 .half value) 3 = byte .half value ⟨0, by decide⟩ ∧
    byteAt (writeValue state 3 .half value) 4 = byte .half value ⟨1, by decide⟩ := by
  exact ⟨writeValue_byte state 3 .half value (by decide) ⟨0, by decide⟩,
    writeValue_byte state 3 .half value (by decide) ⟨1, by decide⟩⟩

/-- 成功したreadは指定範囲の値を返し、共有残り回数だけを一つ減らす。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem readSuccess_fields (address : W 32) (width : Width) (state : State)
    (hpositive : state.remainingReads.val > 0) :
    let (value, next) := readSuccess address width state
    value = readValue state (address.val - 0xFFFFFFF4) width ∧
      next.data0 = state.data0 ∧ next.data1 = state.data1 ∧
      next.remainingReads.val + 1 = state.remainingReads.val ∧
      next.writeCount = state.writeCount := by
  simp [readSuccess, consumeRead]
  omega

/-- データ更新と残り回数を保ち、同じ値の再書込みも含めて共有counterを一つ増やす。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe) -/
theorem writeSuccess_fields (address : W 32) (width : Width) (value : W width.bits)
    (state : State) :
    let next := writeSuccess address width value state
    let updated := writeValue state (address.val - 0xFFFFFFF4) width value
    next.data0 = updated.data0 ∧ next.data1 = updated.data1 ∧
      next.remainingReads = state.remainingReads ∧
      next.writeCount.val = (state.writeCount.val + 1) % 2 ^ 32 := by
  have counters (offset : Nat) :
      let next := countWrite (writeValue state offset width value)
      next.remainingReads = state.remainingReads ∧
        next.writeCount.val = (state.writeCount.val + 1) % 2 ^ 32 := ⟨rfl, rfl⟩
  exact ⟨rfl, rfl, counters (address.val - 0xFFFFFFF4)⟩

/-- write counterは`0xFFFFFFFF`の次に0へwrapする。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe) -/
example :
    (countWrite { reset with writeCount := ⟨0xFFFFFFFF, by decide⟩ }).writeCount = 0 := by
  decide

/-- deviceの受理には要求がProbe内に収まることが必要で、readでは残り回数も正でなければならない。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「受理条件」](../../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem deviceAccept_iff (request : Request) (state : State) :
    deviceAccept request state = true ↔
      0xFFFFFFF4 ≤ request.address.val ∧
        request.address.val + request.width.bytes ≤ 0xFFFFFFFC ∧
          match request with
          | .read .. => 0 < state.remainingReads.val
          | .write .. => True := by
  unfold deviceAccept containsRequest Request.endAddress
  simp only [Bool.and_eq_true, decide_eq_true_eq, and_assoc]
  cases request <;> simp

end Kagura.V1.Conformance.Probe
