(* Analysis only. CHIP_TAGS: every field of the working state gets a named wire at each block
   boundary. CHIP_CUT=<boundary>: at that boundary every field leaves the circuit as an output
   named cutout__<field>, and continues from a fresh input cutin__<field>, so that the mapped netlist's longest
   paths up to and after the boundary can be measured separately. Without either variable this
   is the identity and the Verilog is unchanged. *)
open! Base
open Hardcaml
open Signal

let tags = Option.is_some (Stdlib.Sys.getenv_opt "CHIP_TAGS")
let cut = Stdlib.Sys.getenv_opt "CHIP_CUT"
let extra_outputs : Signal.t list ref = ref []

let tag name (w : Signal.t W.W.t) : Signal.t W.W.t =
  match cut with
  | Some b when String.equal b name ->
    let f pre n s =
      extra_outputs := output ("cutout__" ^ pre ^ n) s :: !extra_outputs;
      input ("cutin__" ^ pre ^ n) (width s)
    in
    let c = State.Chip.map2 State.Chip.port_names w.c ~f:(f "") in
    let t = W.Tmp.map2 W.Tmp.port_names w.t ~f:(f "t_") in
    { W.W.c; t }
  | _ ->
    if not tags
    then w
    else (
      let c = State.Chip.map2 State.Chip.port_names w.c ~f:(fun n s -> wireof s -- (name ^ "__" ^ n)) in
      let t = W.Tmp.map2 W.Tmp.port_names w.t ~f:(fun n s -> wireof s -- (name ^ "__t_" ^ n)) in
      { W.W.c; t })
;;
