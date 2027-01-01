# Specify module path experiment

This branch is a local research implementation of module-path delay behavior.
It starts at `caab7ab65e681b578e620bf7bc5d157ced415891`. The previous local
baseline remains at `research/specify-module-path` (`6152134aea49f9cabee637c9eaf83d30860f5524`).
Do not push this branch.

## Scope and LRM map

The target is IEEE 1800-2023 §§30.4–30.7, §25.6, and corresponding Annex A
grammar A.7.1–A.7.4. The local reference PDF is
`/home/chlu/reference/ieee1800-2023.pdf`; it is user-provided and must not be
committed, copied into the repository, or quoted here. Timing checks (§31) and
SDF (§32) remain outside this experiment. When an excluded feature interacts
with path behavior, Lyra must refuse the construct rather than silently omit
the interaction.

Clause responsibilities:

- §25.6: module ports and inouts are specify terminals; each signal of an
  interface port is available using interface/modport direction rules; a `ref`
  port is not a legal terminal.
- §30.4 and Annex A.7.2: simple, edge-sensitive, and state-dependent paths;
  parallel and full connection mapping; terminal restrictions; condition
  evaluation; `ifnone`; and polarity.
- §30.5 and Annex A.7.4: legal 1/2/3/6/12 delay arities, min:typ:max values,
  transition mapping (Table 30-2), pessimistic X-transition fallback (Table
  30-3), and active-path selection.
- §30.6: compare the module-path delay for each affected path with the sum of
  distributed delays along that path and use the larger delay.
- §30.7 and Annex A.7.1: default inertial pulse filtering, reject/error limits,
  `PATHPULSE$`, invocation controls, pulse style, and cancelled-pulse display.
  Pulse style and showcancelled declarations apply to output terminals and
  must precede the first module path declaration that names those outputs.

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

The implementation must preserve terminal expressions and spans until
elaboration validates them. A parallel path contains one source and one
destination of equal width, paired bit for bit. A full path connects every
source bit to every destination bit; comma-separated source and destination
lists expand to their cross product. Multiple-path statements are full
connections. Edge-sensitive parallel destinations are scalar or a vector
bit-select; full edge-sensitive destinations retain the grammar's list and
select rules. Polarity is timing-analysis metadata and does not change runtime
data propagation. Edge polarity is separate from path polarity.

State-dependent conditions accept the LRM-listed expression forms; their
four-state result is true for 1, X, and Z, and a multi-bit result uses its LSB.
`ifnone` is a default simple path associated by source/destination with
conditional paths; it is not an independent unconditional path if such paths
exist. `ifnone` without corresponding conditional paths acts as an
unconditional simple path. Parse/semantic errors from Slang remain frontend
errors; valid but unimplemented shapes must receive Lyra's explicit refusal.

## Execution model

Each elaborated module instance owns independent runtime path state. The
compiled unit description may be shared, but source history, selected path,
pending destination updates, pulse state, and any prior destination value live
with the instance's runtime scope.

The per-instance path runtime retains each path source's last transition time
and four-state old/new values. Edge-sensitive eligibility uses the observed
transition (including the LRM edge set), not the later current source value.
State-dependent eligibility uses the evaluated condition, with X/Z true as
§30.4.4.1 specifies. For a destination transition, active paths are those
whose sources transitioned at the most recent simulation time and whose
conditions are true; simultaneous latest source changes leave all tied paths
active. Choose the smallest normalized delay among those active paths for the
actual destination transition. `ifnone` participates only when its associated
conditional paths are all inactive. The runtime snapshots the transition and
chosen delay for scheduling so later source changes cannot rewrite that event.

Normalize each constant min:typ:max expression using Lyra's selected timing
corner, clamp negative results to zero, and map delay arities to the twelve
four-state transitions exactly as Table 30-2 states. For omitted X transitions,
Table 30-3 requires the minimum known transition delay for known-to-X and the
maximum for X-to-known. Z transitions use the corresponding 1/2/3/6/12 mapping.
The normalizer is shared HIR/runtime logic, not backend code.

Distributed delay composition is path-specific: compare the selected module
path transition delay against the accumulated distributed delay along that
source-to-destination route, then use the larger. Preserve the route's
distributed delay as runtime metadata; do not add it to the path delay or
apply one output-wide maximum when distinct paths have distinct routes.

Pulse filtering is part of the common runtime path operation. Defaults are
reject and error limits equal to the selected path transition delay, default
style on-event, and no showcancelled. A pulse shorter than reject is removed;
one at least reject but shorter than error is converted to X; one at least
error passes. The trailing-edge delay's limits determine filtering. A negative
pulse cancels the leading edge; showcancelled exposes it through X. On-event
places X at the pending leading-edge time; on-detect places X when the pulse is
detected. Apply path-specific `PATHPULSE$` over global percentage limits, and
local style/showcancelled declarations over their defaults; command-line
controls override local style/showcancelled declarations as §30.7 requires.
SDF precedence is excluded with SDF itself.

## Compiler-layer contracts

- **slang / AST-to-HIR:** collect the whole specify block before lowering
  members, so output pulse declarations and associated `ifnone` paths can be
  validated independent of walker order. Lower resolved `TimingPathSymbol`
  terminal vectors, edge-source/data expression, condition, edge qualifiers,
  path polarity, delay expressions, `PulseStyleSymbol`, and PATHPULSE specparams.
  Resolve interface terminals using elaborated direction and port identity.
  Preserve source spans and explicitly refuse unsupported combinations.
- **HIR:** hold immutable path declarations and pulse policy per specialized
  unit. Represent terminal mapping, normalized transition delay values,
  conditions, distributed-route metadata, and source dependencies explicitly.
  Do not encode a path by attaching its delay to an arbitrary continuous
  assignment. Unit data may be shared; runtime history may not.
- **HIR-to-MIR:** materialize each elaborated instance's path operation and
  terminal references. Register dependencies on every source, condition, and
  destination route. Attach scheduling at the resolved child output-port
  connection, after internal drivers have resolved, and send matured values
  through the existing port/net write path. Keep the functional driver graph
  intact; never create a competing shadow driver on the same destination.
- **MIR/runtime:** own source history, simultaneous-time active-path selection,
  destination transition normalization, scheduled updates, pulse queues, and
  cancellation in a shared runtime primitive. Allocate mutable state per
  instance and destination bit. Independently track each bit's delivered and
  pending values/deadlines, while batching same-time bit events before the
  port/net write. Use one tested transition-table implementation.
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
| `ca0f32abba` planning baseline | §§30.4–30.7; §25.6; Annex A.7.1–A.7.4 | `bazel build //:lyra --jobs=4` passed; version `ca0f32abba1445839a30e5caa06903bb7ebb4d16` | Existing refusal before implementation | Existing refusal before implementation | All path behavior |
| `09b9c3fb1` scalar smoke | §§30.4.2, 30.5, 30.6 | `bazel build //:lyra --jobs=4` passed; executable version matched pre-code HEAD `ca0f32abba1445839a30e5caa06903bb7ebb4d16` | Existing scalar fixture passed, exit 0 | Existing scalar fixture passed, exit 0 | Single unconditional one-bit parallel path and one delay matched to a direct input-to-output continuous assignment. It does not implement source-history selection or path runtime state. Edge-sensitive form remains refused and its targeted refusal test passed, exit 0. |
| `4f9ed0242` scalar timestamp assertion | §§30.5, 30.6 | `bazel build //:lyra --jobs=4` passed; executable version `d23a36db5c40f28d09303371f24d5a795a8f6c8f` | `bazel-bin/lyra run --backend llvm conformance/cases/30_specify_blocks/module_path_delays_its_output/main.sv`: passed, exit 0; monitor asserts output rise at `$time == 15` | Same command with `--backend cpp`: passed, exit 0; asserts `$time == 15` | This only strengthens the original one-delay scalar checkpoint. No generalized path runtime, transition normalization, X/Z selection, or pulse filtering. |
| `a01146f02` one-delay four-state smoke | §30.5.1, Tables 30-2 and 30-3 | `bazel build //:lyra --jobs=4` passed; executable version `4f9ed0242c871fa24dc29f4d08d08f0288dd1030` | Targeted `llvm_tests` case passed, exit 0 | Targeted `cpp_tests` case passed with `--config=nightly`, exit 0 | Confirms timestamps for 0→X, X→Z, Z→1 with a single delay expression. It does not yet test distinct per-transition delays or generalized path selection. |
| `abd85034e` one-delay parallel vector | §§30.4.5, 30.5.1 | Build and both original whole-vector tests passed | Original simultaneous whole-vector fixture passed | Original simultaneous whole-vector fixture passed | Superseded by the staggered-bit reproducer below: this implementation cancels independent bit updates because the whole vector shares one continuous-assignment timer. The vector path is withdrawn and must be explicitly refused until independent per-bit scheduling passes. |
| `7f5f81076` refuse pulse controls | §30.7, Annex A.7.1 | `bazel build //:lyra --jobs=4` passed; version matched HEAD `7f5f81076cf08bfd6ec1d03e50f6d326a2a442da` | Existing scalar/vector regressions passed, exit 0; pulse-controlled path exited 1 with explicit unsupported-form diagnostic | Same results on C++ | Adds no pulse behavior. A path in a scope declaring `pulsestyle_*`, `showcancelled`/`noshowcancelled`, or `PATHPULSE$` is now explicitly refused instead of inheriting the single-delay shortcut. Pulse filtering and invocation controls remain unimplemented. |
| Local standalone path and bit scheduling checkpoint | §§30.4.2, 30.4.5, 30.5.1, 30.6, 30.7 | `bazel build //:lyra --jobs=4` passed; `bazel-bin/lyra --version` matched pre-commit HEAD `5cbd1dc88a28ef0c9989d4538210ff08945414ed` | Direct wire, X/Z, staggered vector, inversion, independent instances, short pulse: pass, exit 0 | Same six pass, exit 0 | Only one-delay unconditional parallel paths with a single undelayed functional driver sourced by the declared input are accepted. Edge/conditional/ifnone/polarity/full paths, 1/2/3/6/12 normalization, min/typ/max selection, distributed-delay comparison, pulse controls and interface terminals remain refused or unsupported. |

The scalar and vector smoke checkpoints temporarily use the existing
continuous-assignment delay field and shared continuous-assignment runtime
path. Those are deliberately narrow checkpoints, not evidence that general
module-path transition or pulse semantics are implemented. Detailed logs,
including commands and exit codes, are saved under
`/home/chlu/lyra-specify-experiment-caab7/` outside the repository; the
logs are `smoke-scalar-checkpoint.log`, `timestamp-checkpoint.log`,
`four-state-checkpoint.log`, `vector-checkpoint-final.log`, and
`pulse-refusal-checkpoint.log`.

### Staggered-bit reproduction and revised architecture

The reproducer drives `a[0]`, `a[1]`, `a[2]`, and `a[3]` at times 10, 11, 12,
and 13 with a four-unit path delay. IEEE 1800-2023 §§30.4.5 and 30.5.1 require
bit-aligned parallel paths, so the output events are `0001@14`, `0011@15`,
`0111@16`, and `1111@17` (after the initial `0000@4`). Both backends on the
old shortcut instead traced only:

```text
TRACE time=4 y=0000
TRACE time=17 y=1111
FATAL: got 2 output traces (expected 5)
llvm exit=1

TRACE time=4 y=0000
TRACE time=17 y=1111
FATAL: got 2 output traces (expected 5)
cpp exit=1
```

The original command output is saved in
`/home/chlu/lyra-specify-experiment-caab7/staggered-baseline-traces.log`.
After disabling vector acceptance, `bazel build //:lyra --jobs=4` passed;
`bazel-bin/lyra --version` and `git rev-parse HEAD` both reported
`f4431bbc49171e0e6542fb4ede3fa5e401ea7fea` after the pulse-refusal test commit. The vector case exits 1 with
`this module path form is not yet supported` on both `--backend llvm` and
`--backend cpp`; the scalar timestamp smoke case passes on both. The separate
The aggregate `module_path_pulse_controls.sv` refusal and independent
`pulsestyle_ondetect`, `pulsestyle_onevent`, `showcancelled`,
`noshowcancelled`, and `PATHPULSE$` refusal fixtures each exit 1 with the
explicit unsupported diagnostic on both backends.

The cause is structural: `LowerDirectParallelPathDelay` turns a module path
into `hir::ContinuousAssign::delay`, whose existing scheduler retains one
whole-vector pending value and timer. It cannot model independent parallel bit
events, pulse width per bit, or an inverted functional output as a separate
path declaration. The required replacement architecture is to keep immutable module-path
declarations in HIR, associate them with a resolved module output connection
in HIR-to-MIR, and use a shared per-instance scheduler with per-bit pending
state. Matured events must write through the original resolved port/net path,
preserving the functional driver graph and net resolution. This plan follows
§30.5's active source/destination transition selection and §30.7's pulse
filtering; a delay shortcut on a procedural or continuous assignment does not
establish those contracts. This architecture is not implemented yet: the
scalar continuous-assignment delay shortcut remains, while vector paths are
refused. The next milestone must replace that shortcut and add the boundary
tests before claiming support for direct, inverted, multi-instance, or pulse
behavior.

Until the direct wire, inverted output, staggered-bit, independent-instance,
and short-pulse boundary tests pass on both backends, no additional path forms
are accepted. Pulse-control forms continue to have separate refusal coverage.

### Standalone path and per-bit scheduling checkpoint

The implementation now carries specify timing outside the functional
continuous assignment. `LowerDirectParallelPathDelay` has been removed. The
AST-to-HIR layer validates a narrow unconditional parallel declaration and
stores a `ModulePathDecl` with source/destination port names, constant delay,
time resolution, and source span. `PublishSignature` publishes the immutable
unit-level declarations once so an instantiation can bind the destination
port. `DataPortConnection` records that binding. When a specified output would
otherwise be collapsed as a net join, the port lowerer preserves a scheduled
port drive; paths without a declaration keep the ordinary net-join behavior.

HIR-to-MIR lowers that output connection into one existing continuous-drive
operation per destination bit. Each bit gets its own pending value and timer
inside the instantiated child scope. The operations use the existing
port-cell endpoint, driver registration, and net/port resolution contracts;
the internal functional assignment remains unchanged and no external output
is assigned around resolution. Both backends consume the same lowered
operations. Inertial rescheduling rejects the short pulse in this supported
one-delay case.

This is a deliberately narrow first runtime slice. The generic per-bit drive
scheduler is shared by the two backends, but there is not yet a general path
arbitration primitive: source-transition history, simultaneous-source
eligibility, transition-specific delay lookup, conditional path selection,
and PATHPULSE threshold processing have not been implemented. Do not infer
those features from the current pulse rejection case. `tests/paths/{llvm,cpp}.yaml`
no longer classifies the staggered vector fixture as a refusal; the five
independent pulse-control refusal fixtures remain intact.

Observed traces, identical on LLVM and C++:

```text
module_path_delays_its_output: All checks passed (output rise asserted at 15)
module_path_single_delay_xz_transitions: All checks passed (X@13, Z@23, 1@33)
module_path_parallel_vector_single_delay:
  TRACE time=4 y=0000
  TRACE time=14 y=0001
  TRACE time=15 y=0011
  TRACE time=16 y=0111
  TRACE time=17 y=1111
module_path_inverted_output:
  TRACE time=3 y=1
  TRACE time=8 y=0
module_path_two_instances:
  TRACE first time=8 y0=1
  TRACE second time=13 y1=1
module_path_short_pulse_rejected:
  TRACE time=4 y=0
```

Each of the six positive cases exited 0 on both backends. Each independent
`pulsestyle_ondetect`, `pulsestyle_onevent`, `showcancelled`,
`noshowcancelled`, and `PATHPULSE$` refusal source exited 1 on both backends
with `this module path form is not yet supported`. No behavior beyond these
asserted forms is accepted. The exact commands used were:

```text
bazel build //:lyra --jobs=2
bazel-bin/lyra run --backend llvm conformance/cases/30_specify_blocks/<case>/main.sv
bazel-bin/lyra run --backend cpp conformance/cases/30_specify_blocks/<case>/main.sv
bazel-bin/lyra run --backend llvm tests/refusals/30_specify_blocks/<pulse-case>.sv
bazel-bin/lyra run --backend cpp tests/refusals/30_specify_blocks/<pulse-case>.sv
```

The preceding staggered-bit reproduction remains in the vector fixture as a
regression with five exact output observations. The old failure trace is
preserved in `/home/chlu/lyra-specify-experiment-caab7/staggered-baseline-traces.log`.

