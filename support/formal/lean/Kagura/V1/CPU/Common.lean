import Kagura.V1.CPU.State

namespace Kagura.V1.CPU

/-- 符号拡張は16-bit即値を整数として読む。

[共通関数](../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
def sext16 (i : W 16) : Int :=
  if i.val < 2 ^ 15 then (i.val : Int) else (i.val : Int) - 2 ^ 16

/-- `low32` は整数を32-bitの範囲へユークリッド剰余で折り返す。

[共通関数](../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
def low32 (x : Int) : W 32 :=
  ⟨(x % (2 ^ 32 : Int)).toNat, by
    have h := Int.emod_nonneg x (by decide : (2 ^ 32 : Int) ≠ 0)
    have hlt := Int.emod_lt_of_pos x (by decide : (0 : Int) < 2 ^ 32)
    omega⟩

/-- `signed32` は32-bit値を2の補数の符号付き整数として読む。

[共通関数](../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
def signed32 (x : W 32) : Int :=
  if x.val < 2 ^ 31 then (x.val : Int) else (x.val : Int) - 2 ^ 32

/-- `sourceSum` は仕様の `S` に対応し、命令開始時のsource値と符号拡張即値を足して32-bitへ折り返す。\
`ADD`の結果とload/storeの実効アドレスを求める。

[共通関数](../../../../../../specs/kagura/v1/cpu.md#3-共通関数) -/
def sourceSum (registers : RegisterFile) (s1 s2 : W 4) (i : W 16) : W 32 :=
  low32 (((registers.read s1).val : Int) + ((registers.read s2).val : Int) + sext16 i)

end Kagura.V1.CPU
