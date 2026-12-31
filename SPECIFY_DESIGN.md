# Specify module path experiment

This branch is a local research implementation of module-path delay behavior.
It starts at `caab7ab65e681b578e620bf7bc5d157ced415891`. The previous local
baseline remains at `research/specify-module-path` (`6152134aea49f9cabee637c9eaf83d30860f5524`).
Do not push this branch.

## Scope and LRM map

The target is IEEE 1800-2023 §§30.4–30.7, and §25.6, “Interfaces and specify blocks.” The scope covers
the syntax accepted by the frontend for path declarations, path conditions and
edge-sensitive paths, delay arities and transition selection, the relationship
between path and distributed delays, and pulse controls. Timing checks are not
module paths and are outside this experiment unless a path construct depends on
them.

The LRM text itself is not checked into this repository. This document records
clause references and the implementation model, not a substitute for the
standard. Any behavior whose required result cannot be established from the
standard and a discriminating conformance case stays explicitly unsupported;
do not resolve such a question from another simulator's behavior.

## Grammar surface

slang's `TimingPathSymbol` is the AST boundary. It provides path connection
kind (parallel or full), path polarity, edge identifier and edge polarity,
optional condition and edge-source expressions, source and destination
terminal expressions, and the ordered delay expressions. It represents
unconditional, conditional, and `ifnone` declarations through the same symbol
with condition/state-dependence metadata. `PulseStyleSymbol` represents
`pulsestyle_ondetect`, `pulsestyle_onevent`, `showcancelled`, and
`noshowcancelled`; `PATHPULSE$` declarations are specparams. The frontend also accepts path terminals reached through interface
ports; interface-contained specify behavior is part of §25.6 and must be tested
separately from ordinary module paths.

The implementation must preserve the distinction between all source/destination
terminals in a full path and the single aligned pair in a parallel path. It
must explicitly refuse a parsed form until all its terminal mapping, edge,
condition, delay, and pulse rules are implemented. It must not silently lower
an unsupported form as an ordinary continuous assignment.

## Execution model

Each elaborated module instance owns independent runtime path state. The
compiled unit description may be shared, but source history, selected path,
pending destination updates, pulse state, and any prior destination value live
with the instance's runtime scope.

For every observed source transition, path evaluation records the old and new
four-state source values and simulation time. It determines whether a declared
path is eligible from its edge qualifier and condition, chooses the applicable
destination transition delay, composes it with any distributed delay as the LRM
requires, and schedules a destination update. The destination update is based on
the transition selected by the path model, not on a later re-read of a source
that may have changed. Competing paths to a destination and events that arrive
before an earlier update matures must follow the LRM's path and pulse rules.

Pulse filtering is part of the common runtime path operation. It uses the
relevant pending transitions, rejection/error limits, pulse style, and
show-cancelled policy to either retain, cancel, or expose a pulse. Both
backends must enter this same runtime operation; backend emitters may only
materialize its typed operands and calls.

## Compiler-layer contracts

- **slang / AST-to-HIR:** consume resolved `TimingPathSymbol` expressions,
  terminal order, conditions, qualifiers, and delay values. Preserve source
  spans and produce explicit diagnostics for unsupported shapes.
- **HIR:** store immutable, per-unit path declarations and their lowered
  expressions. Keep path semantics out of backend-specific render code.
- **HIR-to-MIR:** lower declaration data and per-instance construction into
  shared MIR operations. Establish dependencies on the terminals and conditions
  the path observes, plus destination storage it can update.
- **MIR/runtime:** own transition history, delay selection, scheduling, and
  pulse filtering in a shared runtime primitive. Instance state is allocated
  with the instance, not in unit-global storage.
- **LLVM and C++ backends:** mechanically emit the same MIR operations. No
  transition table, path arbitration, or pulse decision is duplicated in either
  backend.

This follows `docs/architecture/north_star.md` (per-unit artifacts, per-instance
runtime data), `hir.md`, `compiler_overview.md`, `compilation_unit_model.md`,
`scheduling.md`, `net_resolution.md`, `backend_contract.md`, and
`emission_model.md`.

## Checkpoints and verification

Each implementation checkpoint is a local commit. The initial smoke checkpoint
is the existing scalar fixture
`conformance/cases/30_specify_blocks/module_path_delays_its_output/main.sv`.
Every implemented path form or timing rule adds positive and negative
conformance cases, runs on LLVM and C++, and updates `tests/paths/{llvm,cpp}.yaml`
only for behavior that is actually implemented. Tests should include transition
history, X/Z, close spacing, delay composition, pulse boundaries, and separate
instances. The refusal remains for each unimplemented form.

For each milestone, record the applicable LRM clauses, exact build/test commands,
both backend results, and remaining gaps below. Required build command:
`bazel build //:lyra --jobs=4`.

### Milestones

| Commit | LRM clauses | Build | LLVM | C++ | Remaining gaps |
|---|---|---|---|---|---|
| `ca0f32abba` planning baseline | §§30.4–30.7; §25.6 as applicable | `bazel build //:lyra --jobs=4` passed; `bazel-bin/lyra --version` = `ca0f32abba1445839a30e5caa06903bb7ebb4d16` | Existing refusal before implementation | Existing refusal before implementation | All path behavior |
| Scalar smoke (next local commit) | §30.4 path declaration; §30.5 delay application (single scalar case) | `bazel build //:lyra --jobs=4` passed; version matched implementation HEAD `ca0f32abba1445839a30e5caa06903bb7ebb4d16` | `bazel-bin/lyra run --backend llvm conformance/cases/30_specify_blocks/module_path_delays_its_output/main.sv` passed, exit 0 | Same with `--backend cpp`, passed, exit 0 | Only a one-bit direct parallel path with one delay and no condition, edge qualifier, polarity, distributed delay, or pulse control. No source transition history or path-specific per-instance state yet. Edge-sensitive path remains refused; refusal test passed via `bazel test //tests:refusal_tests --jobs=4 --test_filter=30_specify_blocks.module_path --test_output=errors` (exit 0). |

The scalar smoke uses the existing continuous-assignment delay field and shared
continuous-assignment runtime path. That is a deliberately narrow checkpoint,
not evidence that general module-path transition or pulse semantics are
implemented. Detailed logs, including commands and exit codes, are saved under
`/home/chlu/lyra-specify-experiment-caab7/` outside the repository; the
checkpoint log is `smoke-scalar-checkpoint.log`.

Before implementing transition-table selection, pulse rejection/cancellation,
and path/distributed-delay composition, verify the exact applicable wording and
tables in IEEE 1800-2023 §§30.5–30.7. Those normative pages were not available
in the checkout or workspace during this checkpoint. Do not infer those rules
from another simulator. The implementation remains explicitly incomplete until
the clauses are checked against the standard and conformance cases.

