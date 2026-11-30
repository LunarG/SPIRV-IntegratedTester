# Adding Tests

See [README.md](./README.md) for how to build and run the tests.

The tests run under [lit](https://llvm.org/docs/CommandGuide/lit.html), the test runner of LLVM, so the lit documentation applies to the directives in a test file.

To add a test, put a shader file into the folder of its topic:

```
tests/
  smoke/      One minimal test for each compiler
  types/      Debug information for types
  inlining/   Debug information for inlined functions
  variables/  Debug information for variables, parameters, and swizzles
  filecheck/  Tests of the FileCheck tool (text files, not shaders)
```

The folder gives the topic. The file extension gives the shading language. Thus tests for the same topic in slang, GLSL, and HLSL are in the same folder. If no folder fits the topic of a new test, make a new folder.

lit finds test files by their extension. The list of extensions is `config.suffixes` in `tests/lit.cfg.py`. You do not register a test or change the build system.

## The `// RUN:` lines

Each test file contains all that the test needs:

- One or more `// RUN:` lines give the commands. lit runs them in sequence and stops at the first command that fails.
- One `// REQUIRES:` line names the compiler of the test.
- One or more `// CHECK:` lines give the SPIR-V patterns that the test asserts.

lit adds nothing to a `RUN:` line. Each test writes all of its flags. These are the standard forms for each compiler:

```slang
// RUN: %slangc %s -target spirv -g -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc
```

```glsl
// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: glslang
```

```hlsl
// RUN: %dxc %s -spirv -T cs_6_0 -E main -Zi -fspv-debug=vulkan-with-source -Fo %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: dxc
```

The last `RUN:` line sends the disassembly through a pipe to `%check`. `%s` is the check file, so the `CHECK:` lines of the test are the rules.

To run spirv-opt, add a step that writes to a different file. Then lit keeps both SPIR-V files for inspection:

```glsl
// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_opt %t.spv -O -o %t.opt.spv
// RUN: %spirv_dis %t.opt.spv | %check %s
```

## The `// REQUIRES:` line

The `REQUIRES:` line names the compiler that the test needs: `slangc`, `glslang`, or `dxc`. `tests/lit.cfg.py` adds a lit feature for each compiler that CMake found. If the feature is missing, lit does not run the test and reports it as `UNSUPPORTED`.

A test without a `REQUIRES:` line always runs. Only a test that needs no compiler, such as a test in `tests/filecheck/`, can omit it.

## Stage, profile, and optimization level are explicit

The `RUN:` lines select the shader stage or profile with the flags of the compiler, such as `-S <stage>` or `-T <profile>`.

The optimization level is also explicit when it is not the default of the compiler. The defaults are different:

- The default of slang optimizes. `-O0` disables optimization.
- The default of dxc optimizes. `-Od` disables optimization.
- The default of glslang does not optimize. A test adds a `%spirv_opt` step for optimized SPIR-V.

## glslang: naming a file `<name>.<stage>.glsl` skips `-S <stage>`

glslang can get the shader stage from the file name. For example, glslang compiles `example.comp.glsl` as a compute shader without `-S comp`. Use a `.<stage>.glsl` suffix, such as `.vert.glsl`, `.frag.glsl`, or `.comp.glsl`. Then the `RUN:` line does not need the stage flag.

This method is safe. A `.glsl` file without a stage in its name or an explicit `-S` fails at compile time. glslang does not guess the stage.

glslang also accepts the stage suffix alone, without `.glsl`, such as `example.comp` or `example.frag`. For this reason, `config.suffixes` includes all the stage names of glslang.

If you do not want to rename the file, `-S <stage>` continues to work.

## dxc: the entry point

By default, dxc looks for an entry function with the name `main`. If no such function exists, dxc fails to compile. The tests write `-E <name>` in each dxc `RUN:` line, also for `main`. Thus each `RUN:` line shows the entry point.

## Available substitutions

| Substitution | Description |
|---|---|
| `%s` | The test file path |
| `%S` | The folder of the test file. Use `%S/Inputs/<file>` for an input file of a test |
| `%t` | The path of a temporary file for the test, in `build/tests/<folder>/Output/`. Add an extension for more files, for example `%t.spv` and `%t.opt.spv` |
| `%slangc` | Path to slangc (if found) |
| `%glslang` | Path to glslang (if found) |
| `%dxc` | Path to dxc (if found) |
| `%spirv_dis` | Path to the spirv-dis executable |
| `%spirv_opt` | Path to the spirv-opt executable |
| `%spirv_val` | Path to the spirv-val executable |
| `%check` | Path to the FileCheck executable |

`%check` reads the input from stdin. To read a file instead, use `%check --input-file <file> <check-file>`.

## Documenting a known defect: the `// XFAIL:` directive

A test can document a defect that is not fixed yet. Such a test has one `// XFAIL: *` line. The next line is a comment that gives the defect and its effect:

```slang
// RUN: %slangc %s -target spirv -g -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc
// XFAIL: *
// The known defect is SPIRV-Tools#6718. After spirv-opt, a DebugValue names an OpUndef.
```

lit reads the value of `XFAIL:` as a list of feature expressions, not as text. The value `*` means that the test is expected to fail in all configurations. Thus the reason goes on the next line, in the form `The known defect is <issue>. <summary>.` The reason is required. A URL in the reason is optional. The directive applies to the whole file.

Do not write `XFAIL:`, `RUN:`, `REQUIRES:`, `UNSUPPORTED:`, or `CHECK:` in the reason or in other comments. lit and FileCheck find these keywords at any position in a line. Thus such text becomes a live directive.

**The `CHECK:` lines assert the output that the tooling must emit, not the output that it emits today.** Thus the test fails, and the reason tells why the correct output is missing. When the defect is fixed upstream, the test starts to pass. You do not need to change the test.

### How results are reported

| Status | Meaning | Effect on the suite |
|---|---|---|
| `XFAIL` | A test with the directive failed, as expected | Not a failure. Exit code stays 0 |
| `XPASS` | A test with the directive passed | **A failure.** Exit code is non-zero |

For an expected failure, lit prints one line that names the test. Thus the defect is visible on each run. The reason is in the test file:

```
XFAIL: SPIRV-IntegratedTester :: variables/inout_scalar.slang (17 of 88)
```

The summary counts these tests as `Expectedly Failed`. To list them in the summary, use `--show-xfail`. To see the full FileCheck diagnostic, use `-a`. The `-v` option does not show the output of an expected failure.

An unexpected pass is the purpose of the directive. It has one of two causes. Find the cause before you change the test:

1. The defect was fixed upstream. Remove the `XFAIL:` line.
2. A `CHECK:` line became less strict until it matched. Restore the line.

### Before you write one

An `XFAIL` test asserts output that does not exist yet. Thus the test can demand a change that the tooling must not make. `NonSemantic.Shader.DebugInfo.100` instructions are non-semantic. They must never change the semantic instructions of a module. To report the conditions that each assertion must meet, run `python3 check_debug_operands.py <test>`.
