(* Whole-chip lockstep: the reference model against the chip RTL, every register and pad output
   in every cycle, memories at the end (spec/circuit/xcheck). *)
open Spec_xcheck

let () = Lockstep.set_circuit (fun () -> Chip_rtl.Top.circuit ~debug:true ())

let%expect_test "chip RTL in lockstep with the reference model" =
  Printf.printf "circuit under test: %s\n" (Hardcaml.Circuit.name (Lockstep.circuit ()));
  List.iteri
    (fun k (name, o) -> Campaign.scenario ~name ~seed:(31 + k) ~runs:2 o)
    [ "core", { Stim.rules = false; trace = false; line = false; fuzz = false; frames = false; directed = false; run = 30 }
    ; "rules", { Stim.rules = true; trace = true; line = false; fuzz = false; frames = false; directed = false; run = 30 }
    ; "frames", { Stim.rules = true; trace = true; line = false; fuzz = false; frames = true; directed = false; run = 40 }
    ; "fuzz", { Stim.rules = true; trace = true; line = true; fuzz = true; frames = false; directed = false; run = 40 }
    ; "directed", { Stim.rules = false; trace = true; line = false; fuzz = false; frames = false; directed = true; run = 20 }
    ];
  [%expect {|
    circuit under test: chip_core
    core: 2 runs, 126721 cycles, 0 mismatches, 0 port conflicts, 0 memory words differ
      coverage: fault ILLEGAL 6, fault LATE 11, fault PCBOUND 6, fetch 68, pad change 64, wait cycle 21476
      ops fetched: 14 of 48 kinds; not fetched: NOP ALU SHV CRC LDX ST STX JMP JAL JR BRI BBIT BST HALT TRAP PINR PINM PDRM PINI PDRI OUTS OUTSC INS INSC PINRD TNOW TADDI TADDR TPERR PULL PUSH EMIT IOR IOW
    rules: 2 runs, 126216 cycles, 0 mismatches, 0 port conflicts, 0 memory words differ
      coverage: blame verdict 1, fail verdict 2, fault ILLEGAL 5, fault IOPERM 8, fault LATE 10, fetch 6392, pad change 47, trace record 2393
      ops fetched: 10 of 48 kinds; not fetched: NOP ALU SHV CRC LD ST STX JMP JAL JR BR BRI BPIN BST HALT TRAP PDIR PINR PINM PDRM PINI PDRI OUTS INS INSC TNOW TADDI TADDR TPERI TPERR TGET TSET WAITP WAITS PUSH EMIT IOR IOW
    frames: 2 runs, 180606 cycles, 0 mismatches, 0 port conflicts, 0 memory words differ
      coverage: blame verdict 1, fault IOPERM 15, fault LATE 6, fault PCBOUND 1, fetch 18024, line drives 1796, line tx begin 4, line tx bit 170, line tx end 4, pad change 225, trace record 3116, wait cycle 6
      ops fetched: 17 of 48 kinds; not fetched: NOP ALU SHI SHV LDX ST STX JAL JR BR BRI BBIT BPIN BST HALT TRAP PDIR PDRI INS INSC PINRD TNOW TADDR TPERI TPERR TGET TSET WAITS PUSH IOR IOW
    fuzz: 2 runs, 140299 cycles, 0 mismatches, 0 port conflicts, 0 memory words differ
      coverage: fault LATE 6, fault PCBOUND 8, fault PINOWN 13, fetch 6066, line drives 154, line rx stuff error 6, line tx begin 1, line tx bit 29, line tx end 1, pad change 121, trace record 3600, wait cycle 98
      ops fetched: 15 of 48 kinds; not fetched: NOP ALU ALUI SHV CRC LD LDX STX JMP JAL JR DJNZ BBIT BPIN HALT TRAP PDIR PINR PINM PDRM PINI PDRI INSC PINRD TNOW TADDI TADDR TPERI TPERR WAITS PUSH IOR IOW
    directed: 2 runs, 176607 cycles, 0 mismatches, 0 port conflicts, 0 memory words differ
      coverage: fault LATE 4, fetch 37268, line drives 7051, line rx bit 928, line rx crc good 13, line rx end 13, line rx start 13, line tx begin 23, line tx bit 1688, line tx end 23, pad change 2137, pad change while a rule repairs 1499, rule repaired 1, trace record 4399
      ops fetched: 8 of 48 kinds; not fetched: NOP ALU SHI SHV CRC LD LDX ST STX JAL JR BR BRI DJNZ BPIN BST HALT TRAP PDIR PINR PINM PDRM PINI PDRI OUTS OUTSC INS INSC PINRD TADDR TPERI TPERR TGET TSET WAITP WAITS PULL IOR IOW IOWI
    |}]
;;
