(* Verilog of the chip core (rtl/chip), the circuit the TT wrapper instantiates. *)
open! Base
open Hardcaml

let () = Rtl.print Verilog (Chip_rtl.Top.circuit ())
