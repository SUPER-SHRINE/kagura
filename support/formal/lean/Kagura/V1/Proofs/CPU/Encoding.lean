import Kagura.V1.CPU.Encoding

namespace Kagura.V1.CPU

/-! ## fieldの配置と抽出 -/

/-- 幅付きfieldの値は指定範囲のビット列に等しい。

[共通記法のビット列](../../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
theorem extractField_spec {n : Nat} (word : W n) (high low : Nat)
    (valid : low ≤ high ∧ high < n) :
    (extractField word high low valid).val = bits word high low valid := rfl

/-- 予約opcodeを含む全32-bit wordについて、各fieldの値は命令表のbit範囲に等しい。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem decodeFields_spec (word : W 32) :
    (decodeFields word).opcode.val = bits word 31 28 (by decide) ∧
    (decodeFields word).destination.val = bits word 27 24 (by decide) ∧
    (decodeFields word).source1.val = bits word 23 20 (by decide) ∧
    (decodeFields word).source2.val = bits word 19 16 (by decide) ∧
    (decodeFields word).immediate.val = bits word 15 0 (by decide) := by
  simp only [decodeFields, extractField_spec, and_self]

/-- encodeした命令語の値は、5 fieldを仕様のbit位置へ配置した和に等しい。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem encode_layout (mnemonic : Mnemonic) (destination source1 source2 : W 4)
    (immediate : W 16) :
    (encode mnemonic destination source1 source2 immediate).val =
      (opcode mnemonic).val * 2 ^ 28 + destination.val * 2 ^ 24 +
        source1.val * 2 ^ 20 + source2.val * 2 ^ 16 + immediate.val := rfl

/-- pack後のfield抽出は、予約opcodeを含め元の5 fieldを回復する。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem decodeFields_rawPack (fields : RawFields) :
    decodeFields (rawPack fields) = fields := by
  cases fields <;>
    simp [Fin.ext_iff, decodeFields, extractField, rawPack, rawPackNat, bits] <;> omega

/-- 任意の32-bit wordはfield抽出後のpackで再構成できる。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem rawPack_decodeFields (word : W 32) : rawPack (decodeFields word) = word := by
  apply Fin.ext
  simp [rawPack, rawPackNat, decodeFields, extractField, bits]
  omega

/-! ## opcode表と実行可能decoder -/

/-- `decodeOpcode` は12個すべての命令名を `opcode` から復元する。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem decodeOpcode_opcode (mnemonic : Mnemonic) :
    decodeOpcode (opcode mnemonic) = some mnemonic := by
  cases mnemonic <;> decide

/-- opcodeが等しいなら命令名も等しい。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem opcode_injective : Function.Injective opcode := by
  intro left right h
  apply Option.some.inj
  calc
    some left = decodeOpcode (opcode left) := (decodeOpcode_opcode left).symm
    _ = decodeOpcode (opcode right) := congrArg decodeOpcode h
    _ = some right := decodeOpcode_opcode right

/-- decoderが返す命令名のopcodeは入力opcodeと一致する。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem opcode_decodeOpcode (op : W 4) {mnemonic : Mnemonic}
    (h : decodeOpcode op = some mnemonic) : opcode mnemonic = op := by
  unfold decodeOpcode at h
  have hit := List.find?_some h
  exact eq_of_beq hit

/-- `opcodeSet` はdecoderの成功と同値である。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem opcodeSet_iff_decoder_succeeds (op : W 4) :
    opcodeSet op ↔ (decodeOpcode op).isSome := by
  rw [Option.isSome_iff_exists]
  constructor
  · rintro ⟨mnemonic, rfl⟩
    exact ⟨mnemonic, decodeOpcode_opcode mnemonic⟩
  · rintro ⟨mnemonic, h⟩
    exact ⟨mnemonic, opcode_decodeOpcode op h⟩

/-- `decodeOpcode` は命令表にないopcodeに限って `none` を返す。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem decodeOpcode_none_iff_not_mem (op : W 4) :
    decodeOpcode op = none ↔ ¬ opcodeSet op := by
  rw [opcodeSet_iff_decoder_succeeds]
  cases decodeOpcode op <;> simp

/-- 全word decoderは予約opcodeを拒否し、命令表にあるopcodeを受け入れる。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem decode_none_iff_not_mem (word : W 32) :
    decode word = none ↔ ¬ opcodeSet (decodeFields word).opcode := by
  rw [← decodeOpcode_none_iff_not_mem]
  cases h : decodeOpcode (decodeFields word).opcode <;> simp [decode, h]

/-- decoderが `none` を返すopcodeは6、10、14、15に限られる。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem decodeOpcode_reserved : ∀ op : W 4,
    decodeOpcode op = none ↔
      op.val = 6 ∨ op.val = 10 ∨ op.val = 14 ∨ op.val = 15 := by
  decide

/-! ## encoding と decoding の往復性 -/

/-- encode後のdecodeは命令名と全fieldを保つ。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem decode_encode (mnemonic : Mnemonic) (destination source1 source2 : W 4)
    (immediate : W 16) :
    decode (encode mnemonic destination source1 source2 immediate) =
      some { mnemonic, destination, source1, source2, immediate } := by
  rw [decode, encode, decodeFields_rawPack]
  dsimp only
  rw [decodeOpcode_opcode]

/-- 構造化した命令にも同じ往復性が成り立つ。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem decode_encodeInstruction (instruction : Instruction) :
    decode (encodeInstruction instruction) = some instruction := by
  cases instruction with
  | mk mnemonic destination source1 source2 immediate =>
      exact decode_encode mnemonic destination source1 source2 immediate

/-- decodeされた命令を再度encodeすると元のwordに戻る。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem encode_decode (word : W 32) (instruction : Instruction)
    (h : decode word = some instruction) : encodeInstruction instruction = word := by
  cases hname : decodeOpcode (decodeFields word).opcode with
  | none => simp [decode, hname] at h
  | some mnemonic =>
      simp [decode, hname] at h
      subst instruction
      dsimp only [encodeInstruction, encode]
      rw [opcode_decodeOpcode _ hname]
      exact rawPack_decodeFields word

/-- opcodeが表にあるときに限り、命令の5-tupleがただ1つ存在する。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
theorem instruction_exists_unique_iff (word : W 32) :
    (∃ instruction : Instruction,
      encodeInstruction instruction = word ∧
        ∀ other : Instruction, encodeInstruction other = word → other = instruction) ↔
      opcodeSet (decodeFields word).opcode := by
  have hs : opcodeSet (decodeFields word).opcode ↔ (decode word).isSome := by
    rw [opcodeSet_iff_decoder_succeeds]
    cases h : decodeOpcode (decodeFields word).opcode <;> simp [decode, h]
  rw [hs, Option.isSome_iff_exists]
  constructor
  · rintro ⟨instruction, rfl, _⟩
    exact ⟨instruction, decode_encodeInstruction instruction⟩
  · rintro ⟨instruction, hdecode⟩
    refine ⟨instruction, encode_decode word instruction hdecode, ?_⟩
    rintro other rfl
    rw [decode_encodeInstruction] at hdecode
    exact Option.some.inj hdecode

/-! ## 計算例 -/

/-! ## 適合試験の命令語を使った復号例

各ケースの `program.bin` を little-endian で読んだ32ビット値を使う。
入力の命令語と期待する命令名・各フィールドは、`opcode` や `encode` から生成せずに指定する。

[命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/

-- [add/basic](../../../../../../../specs/kagura/v1/conformance/cases/cpu/add/basic/case.toml)
example : decode (0x03120000 : W 32) = some ⟨.add, 3, 1, 2, 0⟩ := by decide

-- [nand/truth-pattern](../../../../../../../specs/kagura/v1/conformance/cases/cpu/nand/truth-pattern/case.toml)
example : decode (0x13120000 : W 32) = some ⟨.nand, 3, 1, 2, 0⟩ := by decide

-- [shift/shl-amount-1-discard-high](../../../../../../../specs/kagura/v1/conformance/cases/cpu/shift/shl-amount-1-discard-high/case.toml)
example : decode (0x23120000 : W 32) = some ⟨.shift, 3, 1, 2, 0⟩ := by decide

-- [mul/basic](../../../../../../../specs/kagura/v1/conformance/cases/cpu/mul/basic/case.toml)
example : decode (0x33120000 : W 32) = some ⟨.mul, 3, 1, 2, 0⟩ := by decide

-- [ldb/positive-components](../../../../../../../specs/kagura/v1/conformance/cases/cpu/ldb/positive-components/case.toml)
example : decode (0x43120010 : W 32) = some ⟨.ldb, 3, 1, 2, 0x10⟩ := by decide

-- [ldh/little-endian-positive-components](../../../../../../../specs/kagura/v1/conformance/cases/cpu/ldh/little-endian-positive-components/case.toml)
example : decode (0x53120010 : W 32) = some ⟨.ldh, 3, 1, 2, 0x10⟩ := by decide

-- [ldw/little-endian-positive-components](../../../../../../../specs/kagura/v1/conformance/cases/cpu/ldw/little-endian-positive-components/case.toml)
example : decode (0x73120010 : W 32) = some ⟨.ldw, 3, 1, 2, 0x10⟩ := by decide

-- [stb/stb-address-components-positive](../../../../../../../specs/kagura/v1/conformance/cases/cpu/stb/stb-address-components-positive/case.toml)
example : decode (0x83120010 : W 32) = some ⟨.stb, 3, 1, 2, 0x10⟩ := by decide

-- [sth/sth-single-access](../../../../../../../specs/kagura/v1/conformance/cases/cpu/sth/sth-single-access/case.toml)
example : decode (0x93120000 : W 32) = some ⟨.sth, 3, 1, 2, 0⟩ := by decide

-- [stw/stw-single-access](../../../../../../../specs/kagura/v1/conformance/cases/cpu/stw/stw-single-access/case.toml)
example : decode (0xB3120000 : W 32) = some ⟨.stw, 3, 1, 2, 0⟩ := by decide

-- [jz/jz-not-taken-basic](../../../../../../../specs/kagura/v1/conformance/cases/cpu/jz/jz-not-taken-basic/case.toml)
example : decode (0xC3120000 : W 32) = some ⟨.jz, 3, 1, 2, 0⟩ := by decide

-- [cmp/ltu-basic](../../../../../../../specs/kagura/v1/conformance/cases/cpu/cmp/ltu-basic/case.toml)
example : decode (0xD3120002 : W 32) = some ⟨.cmp, 3, 1, 2, 2⟩ := by decide

-- [命令encodingのbit layout](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) にあるSTW fieldの配置例。
example : encode .stw ⟨5, by decide⟩ ⟨3, by decide⟩ ⟨7, by decide⟩ ⟨0xA55A, by decide⟩ =
    (0xB537A55A : W 32) := by
  decide

-- [命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) の予約opcode 6もraw fieldとして抽出できる。
example : (decodeFields (0x6123ABCD : W 32)).opcode = ⟨6, by decide⟩ := by
  decide

-- [命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) ではraw fieldを保ち、§6の不正即値検査は行わない。
example : decode (0xD1230003 : W 32) =
    some ⟨.cmp, ⟨1, by decide⟩, ⟨2, by decide⟩, ⟨3, by decide⟩,
      ⟨3, by decide⟩⟩ := by
  decide

-- [命令encoding](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) の予約opcode 6は命令名へdecodeされない。
example : decode (0x6123ABCD : W 32) = none := by
  decide

end Kagura.V1.CPU
