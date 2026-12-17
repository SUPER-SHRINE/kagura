import Kagura.V1.Word

namespace Kagura.V1.CPU

/-- `RawFields` は任意の命令 word から切り出した5つの bit field。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
structure RawFields where
  opcode : W 4
  destination : W 4
  source1 : W 4
  source2 : W 4
  immediate : W 16
  deriving DecidableEq, Repr

/-- `extractField` は指定した bit 区間を幅付き符号なし整数へ取り出す。

[共通記法のビット列](../../../../../../specs/kagura/v1/notation.md#2-ビット列) -/
def extractField {n : Nat} (word : W n) (high low : Nat)
    (valid : low ≤ high ∧ high < n) : W (high - low + 1) :=
  ⟨bits word high low valid, Nat.mod_lt _ (Nat.pow_pos (by decide : 0 < (2 : Nat)))⟩

/-- `decodeFields` は全32-bit wordについて5つの範囲を機械的に抽出する。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def decodeFields (word : W 32) : RawFields :=
  { opcode := extractField word 31 28 (by decide)
    destination := extractField word 27 24 (by decide)
    source1 := extractField word 23 20 (by decide)
    source2 := extractField word 19 16 (by decide)
    immediate := extractField word 15 0 (by decide) }

/-- `rawPackNat` は field 値を切り詰めずに配置する Nat 算術式。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def rawPackNat (fields : RawFields) : Nat :=
  fields.opcode.val * 2 ^ 28 + fields.destination.val * 2 ^ 24 +
    fields.source1.val * 2 ^ 20 + fields.source2.val * 2 ^ 16 + fields.immediate.val

/-- `rawPack` は5 fieldを重ならない位置へ配置する。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def rawPack (fields : RawFields) : W 32 :=
  ⟨rawPackNat fields, by
    have hop := fields.opcode.isLt
    have hd := fields.destination.isLt
    have hs1 := fields.source1.isLt
    have hs2 := fields.source2.isLt
    have hi := fields.immediate.isLt
    dsimp [rawPackNat]
    omega⟩

/-- `Mnemonic` は CPU の12個の命令名。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
inductive Mnemonic where
  | add | nand | shift | mul | ldb | ldh | ldw | stb | sth | stw | jz | cmp
  deriving DecidableEq, Repr

/-- `opcode` は各命令名に仕様表の opcode を対応させる。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def opcode : Mnemonic → W 4
  | .add => ⟨0, by decide⟩
  | .nand => ⟨1, by decide⟩
  | .shift => ⟨2, by decide⟩
  | .mul => ⟨3, by decide⟩
  | .ldb => ⟨4, by decide⟩
  | .ldh => ⟨5, by decide⟩
  | .ldw => ⟨7, by decide⟩
  | .stb => ⟨8, by decide⟩
  | .sth => ⟨9, by decide⟩
  | .stw => ⟨11, by decide⟩
  | .jz => ⟨12, by decide⟩
  | .cmp => ⟨13, by decide⟩

/-- `opcodeSet op` は `op` が命令表にある opcode の像に含まれること。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def opcodeSet (op : W 4) : Prop := ∃ mnemonic, opcode mnemonic = op

/-- `mnemonicTable` は opcode の逆引きに使う命令名一覧。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def mnemonicTable : List Mnemonic :=
  [.add, .nand, .shift, .mul, .ldb, .ldh, .ldw, .stb, .sth, .stw, .jz, .cmp]

/-- `decodeOpcode` は opcode を命令名へ戻し、予約値に `none` を返す。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def decodeOpcode (op : W 4) : Option Mnemonic :=
  mnemonicTable.find? (fun mnemonic => opcode mnemonic == op)

/-- `Instruction` は命令名と同じ word から得た4つの field。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
structure Instruction where
  mnemonic : Mnemonic
  destination : W 4
  source1 : W 4
  source2 : W 4
  immediate : W 16
  deriving DecidableEq, Repr

/-- `encode` は命令名と4 fieldを仕様どおりの32-bit wordへ配置する。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def encode (mnemonic : Mnemonic) (destination source1 source2 : W 4)
    (immediate : W 16) : W 32 :=
  rawPack { opcode := opcode mnemonic, destination, source1, source2, immediate }

/-- `encodeInstruction` は構造化した命令を word にする。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def encodeInstruction (instruction : Instruction) : W 32 :=
  encode instruction.mnemonic instruction.destination instruction.source1
    instruction.source2 instruction.immediate

/-- `decode` は全 word の field を抽出し、表にある opcode だけ命令名へ構造化する。
即値の妥当性はこの段階では調べない。

[命令encoding](../../../../../../specs/kagura/v1/cpu.md#2-命令encoding) -/
def decode (word : W 32) : Option Instruction :=
  let fields := decodeFields word
  match decodeOpcode fields.opcode with
  | none => none
  | some mnemonic =>
      some
        { mnemonic
          destination := fields.destination
          source1 := fields.source1
          source2 := fields.source2
          immediate := fields.immediate }

end Kagura.V1.CPU
