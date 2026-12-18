import Kagura.V1.Conformance.Machine
import Kagura.V1.Proofs.Bus
import Kagura.V1.Proofs.Conformance.Probe
import Kagura.V1.Proofs.Conformance.Reporter
import Kagura.V1.Proofs.Conformance.HighROM
import Kagura.V1.CPU.Trace
import Kagura.V1.Proofs.CPU.Trace

namespace Kagura.V1.Conformance

/-- 5つの割当て範囲と、それ以外が未割当てであることを定める。

[address map](../../../../../../../specs/kagura/v1/conformance/machine.md#2-address-map)
[Bus「受理条件」](../../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem regionAt_spec (address id : Nat) :
    machine.regionAt address = some id ↔
      (id = 0 ∧ address < 0x00010000) ∨
      (id = 1 ∧ 0xFFFFF000 ≤ address ∧ address < 0xFFFFF010) ∨
      (id = 2 ∧ 0xFFFFFFF4 ≤ address ∧ address < 0xFFFFFFF8) ∨
      (id = 3 ∧ 0xFFFFFFF8 ≤ address ∧ address < 0xFFFFFFFC) ∨
      (id = 4 ∧ 0xFFFFFFFC ≤ address ∧ address < 0x100000000) := by
  simp only [Machine.regionAt, machine, region, Bool.and_eq_true, decide_eq_true_eq]
  repeat' split
  all_goals simp <;> omega

/-- 32-bitアドレスではBusの領域判定と試験機の振り分けが一致する。

[address map](../../../../../../../specs/kagura/v1/conformance/machine.md#2-address-map)
[Bus「受理条件」](../../../../../../../specs/kagura/v1/bus.md#受理条件) -/
theorem regionAt_address (address : W 32) :
    machine.regionAt address.val = region address := regionAt_word machine address

/-- Address mapから領域ごとのdevice受理条件へ要求を振り分ける。

[address map](../../../../../../../specs/kagura/v1/conformance/machine.md#2-address-map)
[Test RAM](../../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[High Test ROM](../../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom) -/
theorem dispatch (request : Request) (state : State) :
    let selected := region request.address
    machine.deviceAccept request state = true ↔
      (selected = some 0 ∧ request.endAddress ≤ 65536) ∨
      (selected = some 1 ∧ Reporter.deviceAccept request state.reporter = true) ∨
      ((selected = some 2 ∨ selected = some 3) ∧ Probe.deviceAccept request state.probe = true) ∨
      (selected = some 4 ∧ HighROM.deviceAccept request state.highRom = true) := by
  simp only [machine, Request.endAddress, RAM.size]
  generalize region request.address = selected
  match selected with
  | some 0 | some 1 | some 2 | some 3 | some 4 | some (_ + 5) | none =>
      simp <;> exact decide_eq_true_iff

/-- 試験用接続がFaultを返す条件は、振り分け先の受理条件を満たさないことと同値である。

[address map](../../../../../../../specs/kagura/v1/conformance/machine.md#2-address-map)
[Test RAM](../../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram) -/
theorem connectedAccess_fault_iff (request : Request) (state : State) :
    connectedAccess request state = .fault ↔ machine.deviceAccept request state = false := by
  cases request <;> simp [connectedAccess]

/-- 全byteが同じ割当てregionにある要求では接続とBusの応答が一致する。

[Bus「受理条件」](../../../../../../../specs/kagura/v1/bus.md#受理条件)
[machine「address map」](../../../../../../../specs/kagura/v1/conformance/machine.md#2-address-map) -/
theorem access_eq_connectedAccess (request : Request) (state : State)
    (hone : requestInOneRegion machine request) :
    access machine request state = connectedAccess request state := by
  have haccept : accept machine request state = machine.deviceAccept request state := by
    simp [accept, (regionMatch_true_iff machine request).2 hone]
  cases request <;> simp only [access, read, write, haccept] <;> rfl

/-- 合成machineのRAM配線は既存の64 KiB Test RAMをそのまま呼び出す。

[Test RAM](../../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem ram_transfer (address : W 32) (width : Width) (value : W width.bits)
    (state : State) (hregion : region address = some 0) :
    machine.readSuccess address width state =
      (assembleBytes width (fun j => state.ram (address.val + j.val)), state) ∧
    machine.writeSuccess address width value state =
      { state with ram := RAM.writeMemory address width value state.ram } := by
  simp only [machine, hregion]
  exact ⟨rfl, rfl⟩

/-- Probe AとBのどちらでも、成功時の読出し値と状態更新は共有するProbeの処理に一致する。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[Bus「バイト順」](../../../../../../../specs/kagura/v1/bus.md#バイト順) -/
theorem probe_transfer (address : W 32) (width : Width) (value : W width.bits)
    (state : State) (hregion : region address = some 2 ∨ region address = some 3) :
    let (x, next) := Probe.readSuccess address width state.probe
    machine.readSuccess address width state = (x, { state with probe := next }) ∧
    machine.writeSuccess address width value state =
      { state with probe := Probe.writeSuccess address width value state.probe } := by
  rcases hregion with hregion | hregion <;> simp [machine, hregion]

/-- Reporterの3書込可能fieldは対応するsnapshot fieldへ配線される。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter) -/
theorem reporter_transfer (value : W Width.word.bits) (state : State) :
    machine.writeSuccess 0xFFFFF000 .word value state =
      { state with reporter.status := value } ∧
    machine.writeSuccess 0xFFFFF004 .word value state =
      { state with reporter.caseId := value } ∧
    machine.writeSuccess 0xFFFFF008 .word value state =
      { state with reporter.detail := value } := by
  exact ⟨rfl, rfl, rfl⟩

/-- 通常のHigh Test ROM word readは保存値を返し、machine状態を保持する。

[High Test ROM](../../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom) -/
theorem highROM_normal_read (state : State) :
    Kagura.V1.read machine 0xFFFFFFFC .word state = .ok state.highRom.word state := rfl

/-- 試験用接続はA/Bをまたぐ要求も含め、Probe内の読み書きを一度だけ処理する。
読出しの残数が0ならreadはFaultになる。

[Test Probeの試験用接続](../../../../../../../specs/kagura/v1/conformance/machine.md#test-probeの試験用接続)
[Bus「状態遷移と原子性」](../../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem probe_connected (address : W 32) (width : Width) (value : W width.bits) (state : State)
    (hstart : 0xFFFFFFF4 ≤ address.val) (hend : address.val + width.bytes ≤ 0xFFFFFFFC) :
    let (x, next) := Probe.readSuccess address width state.probe
    (connectedAccess (.read address width) state =
      if 0 < state.probe.remainingReads.val then
        .ok x { state with probe := next }
      else .fault) ∧
    connectedAccess (.write address width value) state =
      .ok () { state with probe := Probe.writeSuccess address width value state.probe } := by
  have hbytes : 0 < width.bytes := by cases width <;> decide
  have hr : region address = some 2 ∨ region address = some 3 := by
    rw [← regionAt_address, regionAt_spec, regionAt_spec]
    omega
  obtain ⟨hread, hwrite⟩ := probe_transfer address width value state hr
  rcases hr with hr | hr <;>
    simp [connectedAccess, dispatch, Request.address, Request.width, hr, Probe.deviceAccept_iff,
      hstart, hend, hread, hwrite] <;> rfl

/-- BusはProbe A/Bまたぎをregion違反としてfaultさせ、stateを変更しない。

[address map](../../../../../../../specs/kagura/v1/conformance/machine.md#2-address-map)
[Bus「受理条件」](../../../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「状態遷移と原子性」](../../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem probe_bus_cross_fault_preserves (state : State) :
    access machine (.read 0xFFFFFFF6 .word) state = .fault ∧
      after state (access machine (.read 0xFFFFFFF6 .word) state) = state := by
  let request : Request := .read 0xFFFFFFF6 .word
  have hA : machine.regionAt (request.byteAddress ⟨0, by decide⟩) = some 2 := by
    decide
  have hB : machine.regionAt (request.byteAddress ⟨2, by decide⟩) = some 3 := by
    decide
  exact distinct_regions_fault_preserves machine request state
    ⟨0, by decide⟩ ⟨2, by decide⟩ 2 3 hA hB (by decide)

/-- 上限を越える要求の開始アドレスはHigh Test ROM内にあり、試験用接続は要求を受理する。

[High Test ROMの試験用接続](../../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続) -/
private theorem highROM_overrun_region_accepts (request : Request) (state : State)
    (hoverrun : 2 ^ 32 < request.address.val + request.width.bytes) :
    region request.address = some 4 ∧ machine.deviceAccept request state = true := by
  have hb : request.width.bytes ≤ 4 := by cases request.width <;> decide
  have hm := (regionAt_spec request.address.val 4).2 (by omega)
  rw [regionAt_address] at hm
  exact ⟨hm, (dispatch request state).2 (Or.inr (Or.inr (Or.inr ⟨hm,
    (HighROM.deviceAccept_iff request state.highRom).2 (Or.inr hoverrun)⟩)))⟩

/-- 試験用接続は上限を越えるreadに0を返し、試験機の全状態を保持する。

[High Test ROMの試験用接続](../../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続) -/
theorem highROM_overrun_connected_read (address : W 32) (width : Width) (state : State)
    (hoverrun : 2 ^ 32 < address.val + width.bytes) :
    connectedAccess (.read address width) state = .ok (0 : W width.bits) state := by
  have ⟨hr, ha⟩ := highROM_overrun_region_accepts (.read address width) state hoverrun
  change region address = some 4 at hr
  simp only [connectedAccess, ha, ↓reduceIte]
  simp only [machine, hr, HighROM.overrun_read_zero state.highRom address width hoverrun]

/-- 試験用接続は上限を越えるwriteに成功を返し、試験機の全状態を保持する。

[High Test ROMの試験用接続](../../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続) -/
theorem highROM_overrun_connected_write (address : W 32) (width : Width)
    (value : W width.bits) (state : State)
    (hoverrun : 2 ^ 32 < address.val + width.bytes) :
    connectedAccess (.write address width value) state = .ok () state := by
  have ⟨hr, ha⟩ := highROM_overrun_region_accepts (.write address width value) state hoverrun
  change region address = some 4 at hr
  simp only [connectedAccess, ha, ↓reduceIte]
  simp only [machine, hr, HighROM.overrun_write_preserves]

/-- 同じ上限超過要求は候補BusではFaultとなり、RAMとdeviceの全stateを保持する。

[Bus「受理条件」](../../../../../../../specs/kagura/v1/bus.md#受理条件)
[Bus「状態遷移と原子性」](../../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性)
[High Test ROMの試験用接続](../../../../../../../specs/kagura/v1/conformance/machine.md#high-test-romの試験用接続) -/
theorem highROM_overrun_bus_read_fault (state : State) :
    Kagura.V1.read machine 0xFFFFFFFE .word state = .fault ∧
      after state (Kagura.V1.read machine 0xFFFFFFFE .word state) = state :=
  read_outside machine 0xFFFFFFFE .word state (by decide)

/-- RESERVEDへのReporter writeはFaultとなり、全machine stateを保持する。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[Bus「状態遷移と原子性」](../../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem reporter_reserved_fault_preserves (state : State) :
    access machine (.write 0xFFFFF00C .word (1 : W 32)) state = .fault ∧
      after state (access machine (.write 0xFFFFF00C .word (1 : W 32)) state) = state := by
  apply rejected_fault_preserves
  have hdevice : machine.deviceAccept (.write 0xFFFFF00C .word (1 : W 32)) state = false := rfl
  simp [accept, hdevice]

/-- Reporter register readは初期snapshotの内容によらず拒否される。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[Bus「状態遷移と原子性」](../../../../../../../specs/kagura/v1/bus.md#状態遷移と原子性) -/
theorem reporter_read_fault_preserves (state : State) :
    access machine (.read 0xFFFFF000 .word) state = .fault ∧
      after state (access machine (.read 0xFFFFF000 .word) state) = state := by
  apply rejected_fault_preserves
  have hdevice : machine.deviceAccept (.read 0xFFFFF000 .word) state = false := rfl
  simp [accept, hdevice]

/-- 成功したSTATUS transactionは書込値に対応するeventを生じさせる。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[runnerのstep実行loop](../../../../../../../specs/kagura/v1/conformance/runner-semantics.md#5-step実行loop) -/
theorem reporter_status_event (state : State) (value : W Width.word.bits) :
    Reporter.eventForResponse
      (request := .write 0xFFFFF000 .word value)
      (access machine (.write 0xFFFFF000 .word value) state) =
        some (Reporter.classify value) := by
  have haccept : accept machine (.write 0xfffff000 .word value) state = true := by
    rw [accept_iff]
    refine ⟨⟨1, ?_⟩, rfl, ?_⟩
    · change ∀ j : Fin Width.word.bytes,
        machine.regionAt ((0xFFFFF000 : W 32).val + j.val) = some 1
      decide
    · change (0xFFFFF000 : W 32).val + Width.word.bytes ≤ 2 ^ 32
      decide
  simp only [access, write, haccept, ↓reduceIte]
  rfl

/-- ResetにはRAMのzero fillと各deviceのreset値が含まれる。

[runnerのsetup順序](../../../../../../../specs/kagura/v1/conformance/runner-semantics.md#4-setup順序)
[Test RAM](../../../../../../../specs/kagura/v1/conformance/machine.md#3-test-ram)
[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[High Test ROM](../../../../../../../specs/kagura/v1/conformance/machine.md#4-high-test-rom) -/
theorem reset_devices (address : Nat) :
    reset.ram address = 0 ∧ reset.reporter = Reporter.reset ∧
      reset.probe = Probe.reset ∧ reset.highRom = HighROM.reset := by
  exact ⟨rfl, rfl, rfl, rfl⟩

/-- 試験機の状態は、指定したRAMと各デバイスの任意の32ビット値を同時に表現できる。

[Test Reporter](../../../../../../../specs/kagura/v1/conformance/machine.md#5-test-reporter)
[device状態](../../../../../../../specs/kagura/v1/conformance/machine.md#6-device状態)
[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[caseのdevice状態](../../../../../../../specs/kagura/v1/conformance/case-format.md#9-device状態) -/
theorem snapshot_exists (ram : RAM.State)
    (status caseId detail reserved data0 data1 remainingReads writeCount word : W 32) :
    ∃ s : State, s.ram = ram ∧
      (s.reporter.status, s.reporter.caseId, s.reporter.detail, s.reporter.reserved) =
        (status, caseId, detail, reserved) ∧
      (s.probe.data0, s.probe.data1, s.probe.remainingReads, s.probe.writeCount) =
        (data0, data1, remainingReads, writeCount) ∧
      s.highRom.word = word :=
  ⟨⟨ram, ⟨status, caseId, detail, reserved⟩, ⟨data0, data1, remainingReads, writeCount⟩, ⟨word⟩⟩,
    rfl, rfl, rfl, rfl⟩

/-- 一回のProbe read消費をCPU例で使う。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[CPU「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch) -/
private def afterProbeRead (state : State) : State :=
  { state with probe := Probe.consumeRead state.probe }

/-- fetchとloadは同じProbe残数を共有し、各成功readで一つ減らす。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[CPU「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[CPU「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
theorem probeWordRead (state : State) :
    Kagura.V1.read machine 0xFFFFFFF8 .word state =
      if 0 < state.probe.remainingReads.val then
        .ok state.probe.data1 (afterProbeRead state)
      else .fault := by
  have haccept : accept machine (.read 0xFFFFFFF8 .word) state =
      decide (0 < state.probe.remainingReads.val) := rfl
  unfold Kagura.V1.read
  simp only [haccept, decide_eq_true_eq]
  split
  · change Result.ok (Probe.readValue state.probe 4 .word) (afterProbeRead state) = _
    rw [(Probe.readValue_data_words state.probe).2]
  · rfl

open Kagura.V1.CPU

/-- Probe Bに置いたLDWのfetch用PCと任意のregister file。

[CPU仕様「アーキテクチャ状態」](../../../../../../../specs/kagura/v1/cpu.md#1-アーキテクチャ状態)
[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe) -/
private def probeLdwInitial (registers : RegisterFile) : CPU.State :=
  ⟨0xFFFFFFF8, registers⟩

/-- PC=FFFFFFF8からFFFFFFF8を32-bit loadする命令word。

[CPU仕様「命令encoding」](../../../../../../../specs/kagura/v1/cpu.md#2-命令encoding)
[CPU仕様「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令) -/
private def loadWordAtProbe : ValidInstruction :=
  ⟨⟨.ldw, 3, 0, 0, 0xFFF8⟩, by decide⟩

/-- 指定したread応答を持つProbeのbus trace entry。

[CPU仕様「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace)
[適合試験CPU caseのbus trace](../../../../../../../specs/kagura/v1/conformance/case-format.md#8-期待するbus-trace) -/
private def probeReadEntry (response : Option (W 32)) : TraceEntry :=
  ⟨.read 0xFFFFFFF8 .word, response⟩

/-- Probe残数0/1/2以上で、PC=FFFFFFF8のLDWがfetch fault/load fault/successに分かれる。

[Test Probe](../../../../../../../specs/kagura/v1/conformance/machine.md#9-test-probe)
[CPU「命令fetch」](../../../../../../../specs/kagura/v1/cpu.md#5-命令fetch)
[CPU「load/store命令」](../../../../../../../specs/kagura/v1/cpu.md#10-loadstore命令)
[CPU「Bus trace」](../../../../../../../specs/kagura/v1/cpu.md#13-bus-trace) -/
theorem cpu_probe_ldw_three_cases (state : State) (registers : RegisterFile)
    (hword : state.probe.data1 = (0x7300FFF8 : W 32)) :
    cpuStepWithTrace machine (probeLdwInitial registers) state =
      if state.probe.remainingReads.val = 0 then
        (.stop (probeLdwInitial registers) state
          (.busFault 0xFFFFFFF8 0xFFFFFFF8 .fetch), [probeReadEntry none])
      else if state.probe.remainingReads.val = 1 then
        (.stop (probeLdwInitial registers) (afterProbeRead state)
          (.busFault 0xFFFFFFF8 0xFFFFFFF8 (.data .word .load)),
            [probeReadEntry (some 0x7300FFF8), probeReadEntry none])
      else
        (.run ⟨0xFFFFFFFC, writeRegister registers 3 0x7300FFF8⟩
          (afterProbeRead (afterProbeRead state)),
          [probeReadEntry (some 0x7300FFF8), probeReadEntry (some 0x7300FFF8)]) := by
  have hfetch := probeWordRead state
  rw [hword] at hfetch
  have decodeWord : decodeValid (0x7300FFF8 : W 32) = some loadWordAtProbe := rfl
  have effectiveAddress : sourceSum registers 0 0 0xFFF8 = 0xFFFFFFF8 := by
    unfold sourceSum
    rw [registers.r0_zero]
    rfl
  have hpc : (0xFFFFFFF8 : W 32).val % 4 = 0 := rfl
  have halign : (0xFFFFFFF8 : W 32).val % Width.word.bytes = 0 := rfl
  by_cases hzero : state.probe.remainingReads.val = 0
  · rw [ite_eq_left hzero]
    rw [ite_eq_right (by omega)] at hfetch
    exact cpuStepWithTrace_fetch_fault machine (probeLdwInitial registers) state hpc hfetch
  · rw [ite_eq_right hzero]
    rw [ite_eq_left (by omega)] at hfetch
    have hload := probeWordRead (afterProbeRead state)
    have hremaining : (afterProbeRead state).probe.remainingReads.val =
        state.probe.remainingReads.val - 1 := rfl
    have hdata : (afterProbeRead state).probe.data1 = 0x7300FFF8 := hword
    rw [hdata, hremaining] at hload
    simp only [cpuStepWithTrace, fetch, probeLdwInitial, hpc, ↓reduceDIte, hfetch,
      cpuExecWithTrace,
      decodeWord, executeValidWithTrace, loadWordAtProbe, memoryOperation, memoryWidth,
      memoryExecWithTrace, effectiveAddress, dataAccessWithTrace, dataAccessWith, halign,
      ↓reduceIte, access, hload]
    rw [effectiveAddress]
    by_cases hone : state.probe.remainingReads.val = 1
    · simp only [hone, show ¬ 0 < (1 : Nat) - 1 by decide, ↓reduceIte]
      rfl
    · simp only [hone, show 0 < state.probe.remainingReads.val - 1 by omega, ↓reduceIte]
      rfl

end Kagura.V1.Conformance
