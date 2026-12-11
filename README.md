# Spike-IFT

Spike-IFT is a RISC-V simulator with dynamic information flow tracking. Every byte of memory, every register, and the program counter carry a security tag. Tags are propagated by each executed instruction according to a given security policy, and perimeter guards block output that the policy does not permit. No changes to the simulated programs are needed.

It is a proof-of-concept software implementation accompanying the paper *A formal model of generic information flow security for dynamic data-driven secure computing*.

## Contents

| Directory | Description |
|---|---|
| `riscv-isa-sim` | [Spike](https://github.com/riscv-software-src/riscv-isa-sim), extended with tag propagation and perimeter guards (`spike-tag`) |
| `tag-parser` | Tool that prepares the tags and the policy for the simulator |
| `riscv-pk` | [RISC-V Proxy Kernel](https://github.com/riscv-software-src/riscv-pk), unmodified |
| `tests` | Test programs with tags, policies, and recorded measurements |

Perimeter guards are implemented in the simulator (`riscv-isa-sim/fesvr/syscall.cc`), where system calls forwarded by the proxy kernel are executed.

## Building

Tested on macOS 26 (Apple silicon) with Apple clang 21 and RISC-V GCC 15.1. Install the prerequisites with [Homebrew](https://brew.sh):

```bash
brew tap riscv-software-src/riscv
brew install riscv-gnu-toolchain dtc
```

Then run the following in the root directory of this repository. Everything is installed into the `install` subdirectory.

```bash
export RISCV="$PWD/install"
mkdir -p build/spike build/pk build/parser

(cd build/spike  && ../../riscv-isa-sim/configure --prefix="$RISCV" && make -j8 && make install)
(cd build/pk     && ../../riscv-pk/configure --prefix="$RISCV" --host=riscv64-unknown-elf && make -j8 && make install)
(cd build/parser && ../../tag-parser/configure --prefix="$RISCV" && make -j8 && make install)
```

## Running the tests

```bash
./run-tests.sh
```

The script runs each test program without and with tag propagation and compares the output with the expected one. It ends with `Passed: 24, failed: 0`.

| Test | Demonstrates |
|---|---|
| `hello-privacy` | Public data is printed, private data is blocked |
| `missing-branch` | Implicit flow: output is blocked whether or not the branch on private data is taken |
| `address-leak` | Implicit flow through a write address: the address tag flows into the PC, so output is blocked |
| `pg-in` | Data read through an input perimeter guard is tagged, and hence not printed |
| `floats` | Propagation through floating-point instructions |
| `half-tag` | Tags of individual bytes in a string |
| `separate-policies` | Interaction of incompatible tags |

## Example

The program in `tests/missing-branch/missing-branch.c` branches on a private variable `a` and then prints a public variable `b`:

```c
if (a > 1) {
    b++;
}
printf("%d\n", b);
```

The variables are tagged in `missing-branch.tags`:

```
atom a : "PP.private"
atom b : "PP.public"
```

The policy in `missing-branch.policy` allows flow from public to private, and only public data to the standard output:

```
topology PP : linear
	"public", "private"

pg out {
	file : "stdout"
	tag = "PP.public"
}
```

Compile the program, and prepare its tags and policy:

```bash
mkdir -p build/example && cd build/example
T=../../tests/missing-branch
riscv64-unknown-elf-gcc $T/missing-branch.c -o missing-branch
$RISCV/bin/tag-parser missing-branch $T/missing-branch.tags $T/missing-branch.policy
```

This creates `policy.mtag` and `tags.mtag`. Run the program without and with tag propagation:

```bash
PK=$RISCV/riscv64-unknown-elf/bin/pk
$RISCV/bin/spike-tag $PK missing-branch
$RISCV/bin/spike-tag --tag-files=policy.mtag,tags.mtag $PK missing-branch
```

The first run prints `5`. The second prints nothing besides the `bbl loader` message: the branch taints the program counter, which in turn taints the printed data, so the perimeter guard blocks it.

Option `-d` starts the interactive debugger, where for example `reg 0 a0` shows a register with its tag. See `tag-parser/README.md` for the syntax of tag and policy files, and `riscv-isa-sim/README.md` for the simulator.

## Measurements

The recorded execution times (in nanoseconds, one run per line) are in the subdirectories of `tests`:

| File | Configuration |
|---|---|
| `time.out` | Original Spike |
| `time-no-tags.out` | Spike-IFT, tag propagation disabled |
| `time-tags.out` | Spike-IFT, tag propagation enabled |

Longer-running programs are in `timing-arithmetic` and `timing-loadstore`. The scripts `run-time.sh` document how the times were measured; running them overwrites the recorded files. They also require the original Spike, modified to report execution times, which is not included.

## Limitations

* A policy must be an acyclic directed graph with at most 256 tags. It is closed reflexively and transitively, so non-reflexive and non-transitive policies are not supported. This is a simplification of the prototype, not of the underlying model: it allows the resulting tags to be precomputed for all pairs of tags.
* Only global variables initialized to nonzero values can be tagged: zero-initialized variables are placed in `.bss` or `.sbss`, which have no contents in the ELF file. `tag-parser` stops with an error if it cannot tag a symbol.
* When incompatible tags interact, the simulator stops with an error.

## Authors and license

The tag propagation in `riscv-isa-sim` and the `tag-parser` were developed by Lovro Habjan as part of a master's thesis:

> Lovro Habjan. *Navidezni stroj s sledenjem pretoku informacij z označevanjem* (Virtual machine with tag-based information flow tracking). Master's thesis, University of Ljubljana, Faculty of Computer and Information Science, 2022. <http://hdl.handle.net/20.500.12556/RUL-142892>

The original repositories are [mag-riscv-isa-sim](https://github.com/habjanlovro/mag-riscv-isa-sim) and [mag-tag-parser](https://github.com/habjanlovro/mag-tag-parser).

As stated in the thesis, its source code is licensed under the GNU General Public License, version 3 or later, and so are our modifications, see `LICENSE`. The original Spike and the proxy kernel are distributed under their own licenses, see `riscv-isa-sim/LICENSE` and `riscv-pk/LICENSE`.
