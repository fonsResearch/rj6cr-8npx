# Chip RTL: method and decisions

Status: in progress (plan step 5). Started 2026-11-21.

## 1. Method

The chip RTL (`rtl/chip/`, library `chip_rtl`) starts as a copy of the specification circuit
(`spec/circuit/`, frozen with specification v1.1) and is changed one restructuring at a time for area
and timing. It keeps the specification circuit's state encoding (`state.ml`) wherever it can, so that:

1. the whole-chip lockstep of `spec/circuit/xcheck` runs unchanged against it
   (`rtl/chip/test/test_lockstep_chip.ml`: reference model against chip, every register and pad
   output in every cycle, memories at the end);
2. "one clock of the chip equals one clock of the specification circuit for every state and every
   input" (plan step 6) is a combinational equivalence of the two next-state and output functions on
   the same registers. Where a restructuring needs state the specification circuit does not have,
   the proof needs an invariant, listed in section 4.

Every restructuring is accepted only with the lockstep at 0 mismatches. Area and timing are measured
with `flow/map/map_timing.sh` (`log/depth_v1_1.md` 5): AREA 0 synthesis as in the TT flow, area on
the typical library, the longest flop-to-flop paths in cells on the slow library, about 0.39 ns per
cell and about 53 cells at 20.83 ns (estimate). Analysis builds: `CHIP_CUT=<boundary>` cuts the
working state at one block boundary (`rtl/chip/probe.ml`) to measure the depth before and after it.

## 2. Restructurings

| # | change | effect (measured) | equivalence argument |
|---|---|---|---|
| C1 | one execute stage for the three threads, after the three timing blocks; in slot s thread (s + 1) mod 4 executes, none in slot 2 | area 663,839 to 548,832 um2 (-17.3 %); longest path 97 to 103 cells | below |
| C2 | the response-rule test of a stored bit computed for both values of the bit from the receiver state before the store, selected with the bit (V4 with latency 0) | line unit 76 to 78 cells: no gain on its own, because the receiver in front of it is as deep (section 3); kept for the receiver rewrite | same function: the test reads the history with the bit shifted in, the CRC after the bit under the same enable, and the count after the store; only the bit-dependent terms are duplicated |

C1. In the specification circuit thread k's execute runs between its own timing block and thread
k + 1's. The shared stage runs after all three timing blocks. This is the same function because an
execute writes only (a) its own thread, (b) the line unit's registers through IOW, and (c) the
EMIT record in the cycle's temporaries; and no later block of the cycle reads any of them: other
threads' timing blocks read their own thread, the rule state and the pads; other threads' execute
and IOR read the line unit from the start of the cycle (V1); the line unit runs before the threads.
An execute makes no memory request (fetch, the data access stage and the trace do). The executing
thread's own timing block still runs before its execute, as the specification requires.

## 3. Where the depth is (after C1)

Longest paths in cells on the slow library, measured with `CHIP_CUT` at block boundaries:

| segment | cells | what |
|---|---|---|
| rule step at the start of the cycle | about 31 to the forwarded count, about 56 to the fault decision | event decode, compares, records in rule order |
| line unit | 73 to 76 | response-rule test of the bit stored in the cycle, verdict records |
| thread timing blocks | 52 to 53 for most thread fields, 66 to 69 for `t_int` | deadline compare against now + 1, the commit check on the forwarded rule state, fire, `t_int` update with the period |
| shared execute | about 40 more, 93 in all | decode, register read, ALU and deadline arithmetic after the timing results |
| faults, trace, host | at most 38 | |

The line unit's path starts at the receive pin's glitch-filter setting (`filt`), runs through
this cycle's synchronised pins (`pv`), the receive-pin select, edge detection, phase correction,
the strobe compare, decoding, destuffing, the store with its window checks (`push_word`) and the
response test. Each stage reads the result of the one before, but nearly every term depends only on
registers; only the pin value and the edge derived from it arrive late. The chip receiver is
therefore to be written as all register-only terms in parallel (for example the strobe for both the
corrected and the uncorrected phase) selected by the late pin value and edge (estimate: 25 to 30
cells). The same approach applies to the timing block and the execute stage.

Lockstep of the chip with C1 and C2 against the reference model, full campaigns of `log/xcheck.md`
(same seeds and sizes, `rtl/chip/xcheck/xcheck_chip.exe`): 88 sessions, 7,106,408 cycles, 0
mismatches, 0 port conflicts, 0 memory words differing; the frames campaign fires response rule 0
364 times and rule 1 132 times. The 2-session `dune test` of the chip fires none, so C2 is covered by
the campaigns only.

Budget: about 53 cells. Planned restructurings, in order: the line unit's response test for both
values of the received bit (V4); a parallel verdict merge; the deadline compare and the period add
computed ahead in the timing block; decode, operand read and ALU moved into the memory stage (cycle
c + 2) so that only the selection that depends on the timing result is left for c + 3.

## 4. Open decisions

| # | question | options |
|---|---|---|
| Q1 | reset style | the specification's synchronous clear (as now: a clear gate in front of every flip-flop and a tie cell on every RESET_B, about 25k um2 of tie cells measured on the skeleton) or the cells' asynchronous reset from the synchronised rst_n (no clear gates; behaviour differs only while reset is asserted) |
| Q2 | configuration storage | flip-flops with enable (as now, about 67 um2 per bit) or latches (about 27 to 31 um2 per bit); needs the latch cell through synthesis and a simulation model (ground-truth item O3) |

## 5. Invariants the equivalence proof will need

None so far.
