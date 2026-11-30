# SPIR-V Integrated Tester

A regression test suite for [NonSemantic.Shader.DebugInfo](https://github.com/KhronosGroup/SPIRV-Guide/blob/main/chapters/shader_debug_info.md).

[Information about adding tests](./ADD_TEST.md)

## Background

Shader debug information goes through three layers of the ecosystem. All three layers must work together:

1. Shading language compilers (slang, glslang, dxc) emit correct debug information.
2. SPIR-V transforms (spirv-opt) keep the debug information.
3. Debugging tools (RenderDoc, NSight, Validation Layers) read and show the debug information correctly.

This project is a file-based regression suite. It finds errors in `Shading language compilers` and `SPIR-V transforms`. The testing of `Debugging tools` is outside the scope of this tool.

## Building

```sh
cmake -B build
cmake --build build
```

CMake gets and builds [effcee](https://github.com/google/effcee) and [SPIRV-Tools](https://github.com/KhronosGroup/SPIRV-Tools). These two are required. CMake also finds as many of [slang](https://github.com/shader-slang/slang), [glslang](https://github.com/KhronosGroup/glslang/), and [dxc](https://github.com/microsoft/directxshadercompiler) as it can. It uses FetchContent or your system `PATH`.

The test runner is [lit](https://llvm.org/docs/CommandGuide/lit.html), the test runner of LLVM. CMake gets lit from PyPI. lit needs Python 3.9 or later. CMake generates two files for lit in the build folder:

- `build/bin/lit` runs lit with the configuration of this build.
- `build/tests/lit.site.cfg.py` holds the paths of the tools.

FileCheck goes to `build/bin/` for all configurations. If CMake builds SPIRV-Tools, its tools also go there. With a multi-config generator, such as Visual Studio, the configuration that you built last supplies the tools. To keep Debug and Release builds apart, use a separate build folder for each configuration, for example `cmake -B build-debug` and `cmake -B build-release`.

### Shader compilers are optional, but you need at least one

Each of slang, glslang, and dxc is optional. If CMake cannot find a compiler, CMake configure gives a warning and continues. Each test names its compiler in a `// REQUIRES:` line. lit does not run a test that needs a missing compiler, and reports the test as `UNSUPPORTED`.

You need **at least one** of the three compilers to run the shader tests. If CMake finds none of them, configure gives a warning, and lit reports every shader test as `UNSUPPORTED`.

CMake looks for each compiler in this order:

1. The local path that you set.
2. A pinned release, through FetchContent, if FetchContent is enabled for that compiler.
3. Your system `PATH`.

Microsoft publishes official dxc binaries only for Windows and Linux (x86_64). There is no official macOS binary. On macOS, CMake always looks for dxc on your `PATH`, and `SPIRV_TESTER_FETCH_DXC` has no effect.

### Optional CMake variables

| Variable | Description |
|---|---|
| `SPIRV_TESTER_SLANG_PATH` | Path to a local slang installation (skips FetchContent) |
| `SPIRV_TESTER_FETCH_SLANG` | Set to `OFF` to disable FetchContent for slang (default: `ON`) |
| `SPIRV_TESTER_GLSLANG_PATH` | Path to a local glslang installation (skips FetchContent) |
| `SPIRV_TESTER_FETCH_GLSLANG` | Set to `OFF` to disable FetchContent for glslang (default: `ON`) |
| `SPIRV_TESTER_DXC_PATH` | Path to a local dxc installation (skips FetchContent) |
| `SPIRV_TESTER_FETCH_DXC` | Set to `OFF` to disable FetchContent for dxc (default: `ON`, no effect on macOS) |
| `SPIRV_TESTER_SPIRV_TOOLS_PATH` | Path to a local SPIRV-Tools installation (skips FetchContent) |
| `SPIRV_TESTER_FETCH_SPIRV_TOOLS` | Set to `OFF` to disable FetchContent for SPIRV-Tools (default: `ON`) |
| `SPIRV_TESTER_LIT_ARGS` | lit options for the `check-all` target and ctest, divided by spaces (default: `-sv`) |

## Running Tests

To run all tests:

```sh
build/bin/lit build/tests
```

To run one folder or one test, give its path in the source tree:

```sh
build/bin/lit tests/variables
build/bin/lit tests/types/example.slang
```

On Windows, run the script with Python, for example `python build/bin/lit build/tests`.

To build the tools and run all tests in one step, build the `check-all` target. It has the same name as the LLVM target:

```sh
cmake --build build --target check-all
```

ctest runs all tests as one ctest test, named `lit`. ctest does not build the tools. Build them before you run ctest:

```sh
ctest --test-dir build
```

With a multi-config generator, also give the configuration, for example `--config Release` to `cmake --build`, or `-C Release` to ctest.

Always run lit through `build/bin/lit`. If you run `lit.py` directly on a path in `tests/`, lit stops with an error. It does not find the tool paths of the build.

These lit options are frequently used:

| Option | Effect |
|---|---|
| `-v` | For each failed test, show the commands and their output |
| `-a` | Show the commands and their output for all tests |
| `-q` | Show only the summary and the failed tests |
| `--show-xfail` | List the expected failures in the summary |
| `--show-unsupported` | List the tests that lit did not run, for example because a compiler is missing |
| `--filter REGEX` | Run only the tests with a path that matches `REGEX` |

The exit code is 0 when no test has an unexpected result.

### Inspecting failures

For a failed test, `-v` shows each command of its `RUN:` lines and the output of the commands.

lit writes the temporary files of a test to the `Output/` folder in the build tree. The file names start with the name of the test file. For example, `tests/variables/swizzle.slang` writes `build/tests/variables/Output/swizzle.slang.tmp.spv`. lit does not delete these files. The next run of the test writes over them.

The disassembly goes through a pipe to `%check`, so lit does not keep it in a file. To see it, run `spirv-dis` on the `.spv` file. The output of `-v` gives the full path of `spirv-dis`.

`-v` does not show the output of a test with an `// XFAIL:` directive, because its failure is expected. To see that output, use `-a`. See [Documenting a known defect](./ADD_TEST.md#documenting-a-known-defect-the--xfail-directive).

## License

Apache License, Version 2.0. See [LICENSE](LICENSE) for the full text.

Source files have the Apache header. Test shaders in `tests/` do not.
