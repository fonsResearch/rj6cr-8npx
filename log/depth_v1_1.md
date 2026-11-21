# Logic depth of the specification circuit, version 1.1

**Sections 1 to 4 are superseded by section 5.** They count levels on the word-level Hardcaml graph,
which charges a conditional update of a record to every bit of every field, also to bits the update
leaves unchanged. Synthesis removes those, so the counts include false paths (510 levels for a netlist
whose routed worst path is about 100 cells). They are kept as the record of what the decisions of
`doc/decisions/spec_v1_1.md` 5 were first based on.

Tool: a logic-depth count over the Hardcaml graph of `Step.step` (scratch, not in the repository):
adders and comparators cost about 2 log2(width) levels, a k-way mux log2(k) + 1, gates 1. Levels are
relative. Calibration: on the routed skeleton run 44777903562, 253 levels were 39.06 ns at the slow
corner, about 0.15 ns per level. At 20.83 ns this puts the budget near 130 levels at the slow corner
(estimate from one calibration point; wires, fan-out and the real cell mapping are not modelled).

## 1. Whole cycle

| circuit | deepest endpoint | levels | slow corner, estimate |
|---|---|---|---|
| v1.0 | blame/fail through every block | about 510 | about 79 ns |
| v1.1 | `fail_valid` | 357 | about 54 ns |
| v1.1, line unit outputs registered (V4) | `th_st` (owner fault) | 148 | about 22 ns |
| v1.1, line unit outputs and rule engine inputs registered | `hstat` (host) | 123 | about 18 ns |

## 2. Each block alone (all block boundaries cut)

| block | levels | deepest output |
|---|---|---|
| line unit | 243 | verdict, symbol mask (`tmp.l_mask` 234) |
| thread fetch to timing | 31 | data enable |
| thread timing | 63 | 32 of them are the serial verdict merge (3) |
| thread execute | about 72 | thread state |
| rule engine | about 60 | thread state (fail-stop) |
| trace | about 31 | trace record |
| host | 123 | `hstat`; program window digest and loaded flag 107, CRC 99 |

## 3. Chains that remain in v1.1

1. **Verdict merge.** The circuit records verdicts one after another (line unit, then up to eight
   candidates per thread in timing, then the rule engine), each step reading the `fail.valid` the
   step before wrote: about 4 levels per candidate, 32 per thread, 112 from the line unit to the end.
   This is a structure of the specification circuit, not of the specification: the first-wins merge
   of V2 is a priority select over candidates that are computed in parallel. No change of the
   specification is needed.
2. **Line unit.** 243 levels inside one block. V4 pipelines it; at about 130 levels per stage this is
   at least two stages (estimate). The stage boundaries and the latency are not fixed yet.
3. **Events, rule engine, owner fault.** Thread timing decides the commit (`t_int` 52 levels), execute
   produces the EMIT code (99), the codes of the three threads are merged (105), the rule engine's
   automaton finds a violation and faults the owner thread with RULE (145 to 148). Commit edges take
   the same route with a shorter front. V3 keeps the commit check (blocking) on the rule state after
   the events of cycle n-1, which registered events plus forwarding meet. V3 does not cover the
   automaton's own result: in v1.1 an event of cycle n that violates a rule records the verdict and
   faults the owner in cycle n, so the owner's pins hold the safe pattern from n + 1 (`machine.md` 9).
4. **Host.** 123 levels inside the host block, from its registered inputs. Under the budget, with
   little margin (estimate).

## 4. After the amendment of V3 (automaton one cycle behind its events)

With the line unit's outputs cut (V4), the deepest endpoint not in the verdict merge is 132 levels
(`th_st`, `th_sv`, `th_sm`): thread 0's own timing and execute (101 levels at the end of its execute),
then 28 levels in the RULE fault application, which the specification circuit writes as twelve
conditional updates in a row (4 rules by 3 threads), each reading the thread state the one before
wrote. The chip applies them as one override of the thread state (a few levels), which leaves about
105 levels (estimate). No chain passes through the automaton any more. The rule engine's step
from its registered inputs feeds the commit checks of the line unit and the threads.

## 5. Measured on mapped netlists

Method: `flow/map/map_timing.sh` maps a circuit with Yosys and LibreLane's AREA 0 ABC script (the TT
flow's strategy, CLOCK_PERIOD 20.83) on the slow corner library (1.08 V, 125 C), then
`flow/map/lpath.py` finds the longest paths between flip-flops in cells. No placement, wires or timing
repair. Calibration: the RTL of the routed skeleton (run 44777903562, commit e539907) has a 101-cell
path by this measure, and post-route slow-corner STA found its worst path at 39.06 ns through about
100 cells: about 0.39 ns per cell, and about 53 cells at 20.83 ns (estimate from one point; the
resizer's gain and the wiring of a different floorplan will differ).

| netlist | mapped area (slow lib) | ABC delay | longest path | from, to |
|---|---|---|---|---|
| routed skeleton, e539907 (calibration) | 297,652 um2 | 54.3 ns | 101 cells | |
| specification circuit, c1e61a5 (v1.1 as first written) | 650,836 um2 | 27.1 ns | 93 cells | `filt6` to `th_sm1`, `th_em1`, verdicts: peer qualification, wire event, violation, RULE fault |
| specification circuit, 4e07ae0 (V3 amended) | 663,839 um2 | 27.4 ns | 97 cells | `rules_sel_start3` to `line_lc6`: forwarded automaton step, a thread's commit check, execute, IOW |

The line unit is not among the longest paths of either. The specification circuit evaluates in one
cycle what the chip will structure differently (serial verdict merge and fault application, the whole
automaton step as the forward); about 95 cells against a budget of about 53 says the chip RTL has to
remove roughly 40 % of the depth of the remaining paths by structure, registered boundaries or both.

