# Conservation and Admission for a Core Transfer Language

Dong Li, ServPP (dong.li@servpp.com). Companion artifact for the
preprint, tag v1.0, 16 December 2026.
Repository: https://github.com/lidonge/spp-conservation-artifact.
The license is Apache-2.0. See [LICENSE](LICENSE). External tools and
the optional compiler checkout are separate distributions.

## Run the finite checks

Use Bash, Python 3.10 or newer, Java 17 or newer for TLC (JDK 25 for the implementation checks) and curl on a Unix-like system.
Allow about 2 GiB for the Java heap plus process overhead. From this
directory run

```sh
sha256sum -c SHA256SUMS
./run.sh
cmp results.tsv out/actual.tsv
python3 counts.py
```

The runner downloads [TLA+ tools 1.8.0](https://github.com/tlaplus/tlaplus/releases/tag/v1.8.0)
to a temporary directory unless TLA_JAR is an absolute path to an existing
tla2tools.jar. Both routes verify SHA-256
`b6cd3c359d6b9f5ee8af6699fb8e0e87606cbbff644954fbe79fd8f4b68da6f7`.
Use `./run.sh Replay Limits` for a subset. Each run replaces
`out/actual.tsv` and the selected logs and configurations. Compare the
whole file with cmp only after a full run. Do not share an output directory
between simultaneous runs.

- [cases.tsv](cases.tsv) lists the module, fault switch, one invariant,
  expectation and remaining constants for each invocation. Ledger.tla
  supplies the common arithmetic. Wallet imports Vote.
- [run.sh](run.sh) and [run.py](run.py) generate one configuration per row
  and invoke TLC in breadth-first mode with one worker, seed 1 and fp 0.
  The row number after the header, module and invariant name identify the
  generated .cfg and .log under out/. Logs include the counterexample trace
  for a failed invariant. Keep generated logs local as TLC records file paths.
- [results.tsv](results.tsv) is the reference. The runner never rewrites it.
  A check requires exit 0, completed exploration and the recorded number of
  distinct states. For a mutant or witness the first failure must name the
  requested invariant and return 12. A dash omits partial exploration counts.
  Parse errors, unsupported configurations and wrong failures stop the run.
- [counts.py](counts.py) summarizes the reference by module. The full suite
  matches 254 rows. Of these, 178 are positive checks on 37 parameter
  settings, 57 exercise 53 mutated settings and 19 seek witnesses such as
  the two wallet schedules or the legacy delta comparison. Settings are
  grouped by module, fault and other constants. Different invariants often
  traverse the same graph. Positive state counts sum to 131,200 once per
  setting and 842,625 once per property run. Different settings can overlap.

## What each model tests

| Module | State and scope | Variations |
|---|---|---|
| Core | Two legs over five positions in two assets. Templates include an FX pair, alias flags, a snapshot read, cancellation and a loop instance. | Cross-asset error, torn update, omitted debit, overflow, missing declaration. Normal coverage assumes the potential paths and their declarations. |
| Limits | Two paths, one physical key, one or two objects. Floors 0 and 5 in both orders, debit 2 from 6. | First match and object-only lookup. The model starts after mapping. |
| Replay | One key, two submissions drawn from six request tuples, four balances. A nonempty response stands for the saved after-image, an empty retry response for mismatch. | Structural equality abstracts a collision-free digest. The legacy witness compares zero placeholders. Mutants compare amounts or recompute. |
| Keys | A ring entry, a log entry, validity and a settlement count for one key. | Early eviction and lookup before expiry. Loss of both copies before flush has the same effect as early eviction and has no duplicate switch. |
| Recovery | Three payments, two inverse slots, one row and eight bound or evidence policies. | Snapshot restore, unchecked inverse, retry and row conflicts. Some policies explore optional fresh keys. |
| Central | Three transactions on four positions, lock sets and a commit list. | Early release, omitted read and a six-key cycle across commands. |
| Ballot | Two to five ordered outcomes from four reply classes. | Counting a late vote. |
| Arrival | Two or three spaces, n unit debits against n minus one, per-space orders and applied sets. | Independent majorities, duplicate apply, dynamic amount and skipped check. |
| Vote | Three commands, three positions and two to four spaces. Phase, response matrix, committed and tentative vectors, publication list. | Registration and publication are atomic. One exclusive retry is compressed to one step. Individual unwind removals interleave. The NoOverlap witness exposes a partial unwind. Mutants relax sign, interval, overlap, installation or cleanup rules. |
| Wallet | Two prescribed orders of corrections to payments of 80 and 50 from 100. | Expected checks both schedules. NotReached must fail at the last step. |
| Interval | Base from −3 to 3, up to three users, changes from −2 to 2 and seven intervals. | Mixed directions, initial value outside on overlap and a hole in the allowed set. |
| Envelope | Three nonzero changes of magnitude 1 or 2, base from −1 to 1 and endpoints from −3 to 3. | Compares all predecessor subsets with the extrema test for the first event. Omitting the upper extreme must fail. |
| Copies | Three comparable prefix images of at most two rounds. | Lost, stale and cold copies, premature acknowledgement. |

These are finite abstractions. They do not execute the production replication
protocol, hash payloads, prove source inference or establish physical durability.

## Optional implementation checks

Use an unmodified, clean [spp-basic checkout at b51ad692](https://github.com/lidonge/spp-basic/tree/b51ad692816874c5721987855b0c3c6601d5c8dc),
JDK 25, Maven 3.9.16 and Python 3. Set ART to the absolute artifact directory
and M2 to a writable, dedicated Maven repository. Run from the checkout root
with no pre-existing Surefire reports.

```sh
mvn -Dmaven.repo.local="$M2" -pl sdk-tools/basic-cli -am -DskipTests package
CLI=sdk-tools/basic-cli/target/spp-basic-cli-1.0-SNAPSHOT.jar
python3 "$ART/probes.py" "$CLI"
TESTS=QuantumStoreTransferTest,JournalQuantumSettlementTest
TESTS="$TESTS,QuantumDeltaReversalTest,SettlementQuantumAccessAdapterTest"
mvn -Dmaven.repo.local="$M2" -pl appframe -am -Dtest="$TESTS" \
    -Dsurefire.failIfNoSpecifiedTests=false test
python3 "$ART/verify_tests.py" "$PWD"
```

[probes.py](probes.py) builds synthetic inputs in temporary directories.
Inferred overlap must be accepted with the APP migration warning. Explicit
overlap, missing source declaration, direct assignment and an out-of-scope
endpoint must each fail with the expected diagnostic.
[verify_tests.py](verify_tests.py) checks the four appframe Surefire XML
reports for 19, 25, 1 and 22 executed tests respectively, with no skips,
errors or failures. The Maven option lets unrelated modules have no match.
The verifier then launches [MixedAlias.java](MixedAlias.java) on the same
test classpath. A self-leg of 0.1 at scale zero is skipped and a distinct
payment of one leaves balances 9 and 1 with two journal rows. These tests
use H2. They do not require a PostgreSQL server or a replica service.

## Tool versions and expected output

Tested with TLA+ tools 1.8.0 (SHA-256 above), OpenJDK 17 for the TLC part,
Python 3.15 and curl on macOS. The implementation checks use JDK 25,
Maven 3.9.16 and spp-basic at b51ad692.

- `sha256sum -c SHA256SUMS` prints `OK` for every listed file.
- `./run.sh` prints one line per case, `<row>-<module>-<invariant> <kind>
  <distinct states>`, and ends with `254 configurations matched` and exits 0. `cmp results.tsv
  out/actual.tsv` then prints nothing.
- `python3 counts.py` ends with the line
  `Total 37 178 57 19 53 131200 842625`.
- `probes.py` prints `inferred`, `accepted`, then each remaining probe name
  followed by its expected diagnostic, and exits 0. `verify_tests.py`
  prints the four test class names with 19, 25, 1 and 22, then runs
  MixedAlias.java.
