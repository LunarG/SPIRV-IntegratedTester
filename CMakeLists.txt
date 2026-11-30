# Copyright (c) 2026 LunarG, Inc.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

cmake_minimum_required(VERSION 3.28)
project(SPIRV-IntegratedTester LANGUAGES CXX)
enable_testing()

# Require C++17.
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED TRUE)

# Require python3.
find_package(Python3 3.9 COMPONENTS Interpreter REQUIRED)

include(FetchContent)

# ---------------------------------------------------------------------------
# effcee and transitive dependencies (required — used to build FileCheck).
# ---------------------------------------------------------------------------
FetchContent_Declare(
    abseil
    GIT_REPOSITORY https://github.com/abseil/abseil-cpp.git
    GIT_TAG 20260107.1
)
FetchContent_Declare(
    re2
    GIT_REPOSITORY https://github.com/google/re2.git
    GIT_TAG 2025-11-05
)
FetchContent_Declare(
    effcee
    GIT_REPOSITORY https://github.com/google/effcee.git
    GIT_TAG main
)
set(ABSL_ENABLE_INSTALL  ON  CACHE INTERNAL "Enable Abseil install")
set(RE2_BUILD_TESTING    OFF CACHE INTERNAL "Disable re2 tests")
set(EFFCEE_BUILD_TESTING OFF CACHE INTERNAL "Disable effcee tests")
set(EFFCEE_BUILD_SAMPLES OFF CACHE INTERNAL "Disable effcee samples")
FetchContent_MakeAvailable(abseil re2 effcee)

# ---------------------------------------------------------------------------
# lit (required). lit is the LLVM test runner. LLVM publishes lit to PyPI as
# a Python package with no dependencies. This block gets that source release,
# so the build does not need the full llvm-project.
# ---------------------------------------------------------------------------
set(LIT_VERSION "23.1.3")
set(LIT_SHA256 "a3d02402ddbc5ecd4df89fac6e64008e0fe6e4c7bafbb8fdb5dab5c50e1396ec")
FetchContent_Declare(
    lit
    URL "https://files.pythonhosted.org/packages/source/l/lit/lit-${LIT_VERSION}.tar.gz"
    URL_HASH SHA256=${LIT_SHA256}
)
FetchContent_MakeAvailable(lit)
set(LIT_PY "${lit_SOURCE_DIR}/lit.py")
message(STATUS "Using FetchContent lit: ${LIT_PY}")

# lit needs the Python psutil module only for a time limit on each test
# (lit --timeout). The tests do not use a time limit by default, so psutil is
# optional. This check only reports if psutil is available.
execute_process(
    COMMAND ${Python3_EXECUTABLE} -c "import psutil"
    RESULT_VARIABLE PSUTIL_RESULT
    OUTPUT_QUIET ERROR_QUIET
)
if(PSUTIL_RESULT EQUAL 0)
    message(STATUS "Found psutil: lit --timeout is available")
else()
    message(STATUS "psutil not found: lit --timeout is not available. "
                   "To use it, install python3-psutil or run 'pip install psutil'.")
endif()

# ---------------------------------------------------------------------------
# Slang
#
# Resolution priority:
#   1. SPIRV_TESTER_SLANG_PATH  — user-specified directory, always wins
#   2. FetchContent             — if SPIRV_TESTER_FETCH_SLANG is ON (default)
#   3. find_program             — system PATH, last resort
# ---------------------------------------------------------------------------
set(SPIRV_TESTER_SLANG_PATH "" CACHE PATH
    "Path to a local slang installation directory (bin/slangc[.exe] must exist inside).")
option(SPIRV_TESTER_FETCH_SLANG
    "Fetch slang via FetchContent if not found via SPIRV_TESTER_SLANG_PATH"
    ON)

if(SPIRV_TESTER_SLANG_PATH)
    # User explicitly pointed us at a slang installation — use it, skip everything else.
    if(WIN32)
        set(SLANG_EXE "${SPIRV_TESTER_SLANG_PATH}/bin/slangc.exe")
    else()
        set(SLANG_EXE "${SPIRV_TESTER_SLANG_PATH}/bin/slangc")
    endif()
    if(NOT EXISTS "${SLANG_EXE}")
        message(FATAL_ERROR
            "SPIRV_TESTER_SLANG_PATH is set to '${SPIRV_TESTER_SLANG_PATH}' "
            "but no slang executable was found at '${SLANG_EXE}'.")
    endif()
    message(STATUS "Using user-provided slang: ${SLANG_EXE}")

elseif(SPIRV_TESTER_FETCH_SLANG)
    # Fetch a known-good slang release.
    set(SLANG_VERSION "2026.10.2")
    if(WIN32)
        set(SLANG_ARCHIVE "slang-${SLANG_VERSION}-windows-x86_64.zip")
        set(SLANG_SHA256 "f21fca4ba78bfb366ef3b282b4926e3efca61c2ffd72a482b024c9f8413331d0")
        set(SLANG_EXE_RELATIVE "bin/slangc.exe")
    elseif(APPLE)
        set(SLANG_ARCHIVE "slang-${SLANG_VERSION}-macos-x86_64.tar.gz")
        set(SLANG_SHA256 "b3722f8108005aaada183915e961881c412c2f43118edb70d5c97a260a71147d")
        set(SLANG_EXE_RELATIVE "bin/slangc")
    else()
        set(SLANG_ARCHIVE "slang-${SLANG_VERSION}-linux-x86_64.tar.gz")
        set(SLANG_SHA256 "e1993c89fe6eb9fce148672ac2b633af1578e413c41b730be446dd8be251376b")
        set(SLANG_EXE_RELATIVE "bin/slangc")
    endif()
    FetchContent_Declare(
        slang_binary
        URL "https://github.com/shader-slang/slang/releases/download/v${SLANG_VERSION}/${SLANG_ARCHIVE}"
        URL_HASH SHA256=${SLANG_SHA256}
    )
    FetchContent_MakeAvailable(slang_binary)
    set(SLANG_EXE "${slang_binary_SOURCE_DIR}/${SLANG_EXE_RELATIVE}")
    message(STATUS "Using FetchContent slang: ${SLANG_EXE}")

else()
    # Fall back to whatever is on the system PATH.
    find_program(SLANG_EXE slangc)
    if(NOT SLANG_EXE)
        message(STATUS "slangc not found; slang tests will not run")
        set(SLANG_EXE "")
    else()
        message(STATUS "Using system slang: ${SLANG_EXE}")
    endif()
endif()

# ---------------------------------------------------------------------------
# SPIRV-Tools (spirv-dis, spirv-opt, spirv-val)
#
# Resolution priority:
#   1. SPIRV_TESTER_SPIRV_TOOLS_PATH    — user-specified directory, always wins
#   2. FetchContent (build from source) — if SPIRV_TESTER_FETCH_SPIRV_TOOLS is ON (default)
#   3. find_program                     — system PATH, last resort
# ---------------------------------------------------------------------------
set(SPIRV_TESTER_SPIRV_TOOLS_PATH "" CACHE PATH
    "Path to a SPIRV-Tools installation directory (bin/spirv-dis[.exe] etc. must exist inside).")
option(SPIRV_TESTER_FETCH_SPIRV_TOOLS
    "Fetch and build SPIRV-Tools via FetchContent if not found via SPIRV_TESTER_SPIRV_TOOLS_PATH"
    ON)

if(SPIRV_TESTER_SPIRV_TOOLS_PATH)
    # User explicitly pointed us at a SPIRV-Tools installation — use it, skip everything else.
    if(WIN32)
        set(SPIRV_DIS_EXE "${SPIRV_TESTER_SPIRV_TOOLS_PATH}/bin/spirv-dis.exe")
        set(SPIRV_OPT_EXE "${SPIRV_TESTER_SPIRV_TOOLS_PATH}/bin/spirv-opt.exe")
        set(SPIRV_VAL_EXE "${SPIRV_TESTER_SPIRV_TOOLS_PATH}/bin/spirv-val.exe")
    else()
        set(SPIRV_DIS_EXE "${SPIRV_TESTER_SPIRV_TOOLS_PATH}/bin/spirv-dis")
        set(SPIRV_OPT_EXE "${SPIRV_TESTER_SPIRV_TOOLS_PATH}/bin/spirv-opt")
        set(SPIRV_VAL_EXE "${SPIRV_TESTER_SPIRV_TOOLS_PATH}/bin/spirv-val")
    endif()
    foreach(_tool SPIRV_DIS_EXE SPIRV_OPT_EXE SPIRV_VAL_EXE)
        if(NOT EXISTS "${${_tool}}")
            message(FATAL_ERROR
                "SPIRV_TESTER_SPIRV_TOOLS_PATH is set to '${SPIRV_TESTER_SPIRV_TOOLS_PATH}' "
                "but '${${_tool}}' was not found.")
        endif()
    endforeach()
    message(STATUS "Using user-provided SPIRV-Tools: ${SPIRV_TESTER_SPIRV_TOOLS_PATH}")

elseif(SPIRV_TESTER_FETCH_SPIRV_TOOLS)
    # Build SPIRV-Tools from source. SPIRV-Headers must be populated first
    # so that SPIRV-Tools' CMake can find it.
    set(SPIRV_HEADERS_TAG "ad9184e76a66b1001c29db9b0a3e87f646c64de0")
    set(SPIRV_TOOLS_TAG   "v2026.2")

    set(SPIRV_HEADERS_SKIP_EXAMPLES ON  CACHE INTERNAL "")
    set(SPIRV_HEADERS_SKIP_INSTALL  ON  CACHE INTERNAL "")
    set(SPIRV_SKIP_TESTS            ON  CACHE INTERNAL "Disable SPIRV-Tools tests")
    set(SPIRV_SKIP_EXECUTABLES      OFF CACHE INTERNAL "We need the executables")

    FetchContent_Declare(
        spirv-headers
        GIT_REPOSITORY https://github.com/KhronosGroup/SPIRV-Headers.git
        GIT_TAG        ${SPIRV_HEADERS_TAG}
    )
    FetchContent_Declare(
        spirv-tools
        GIT_REPOSITORY https://github.com/KhronosGroup/SPIRV-Tools.git
        GIT_TAG        ${SPIRV_TOOLS_TAG}
    )
    # Populate headers first so SPIRV-Tools finds them during its configure.
    FetchContent_MakeAvailable(spirv-headers spirv-tools)

    # The tools go to bin/ in the build folder for each configuration. A
    # generator expression in RUNTIME_OUTPUT_DIRECTORY stops a multi-config
    # generator from adding a Debug/ or Release/ folder. Thus each tool has one
    # path, and the lit site configuration can name it.
    foreach(_tool spirv-dis spirv-opt spirv-val)
        set_target_properties(${_tool} PROPERTIES
            RUNTIME_OUTPUT_DIRECTORY "$<1:${CMAKE_BINARY_DIR}/bin>")
    endforeach()
    set(SPIRV_DIS_EXE "${CMAKE_BINARY_DIR}/bin/spirv-dis${CMAKE_EXECUTABLE_SUFFIX}")
    set(SPIRV_OPT_EXE "${CMAKE_BINARY_DIR}/bin/spirv-opt${CMAKE_EXECUTABLE_SUFFIX}")
    set(SPIRV_VAL_EXE "${CMAKE_BINARY_DIR}/bin/spirv-val${CMAKE_EXECUTABLE_SUFFIX}")
    message(STATUS "Using FetchContent SPIRV-Tools ${SPIRV_TOOLS_TAG}")

else()
    # Fall back to whatever is on the system PATH.
    find_program(SPIRV_DIS_EXE spirv-dis)
    find_program(SPIRV_OPT_EXE spirv-opt)
    find_program(SPIRV_VAL_EXE spirv-val)
    if(NOT SPIRV_DIS_EXE OR NOT SPIRV_OPT_EXE OR NOT SPIRV_VAL_EXE)
        message(FATAL_ERROR
            "Could not find SPIRV-Tools (spirv-dis, spirv-opt, spirv-val). Either:\n"
            "  - Set SPIRV_TESTER_SPIRV_TOOLS_PATH to a SPIRV-Tools installation directory\n"
            "  - Enable SPIRV_TESTER_FETCH_SPIRV_TOOLS to build one automatically\n"
            "  - Ensure spirv-dis, spirv-opt, and spirv-val are on your system PATH")
    endif()
    message(STATUS "Using system SPIRV-Tools: ${SPIRV_DIS_EXE}")
endif()

# ---------------------------------------------------------------------------
# glslang
#
# Resolution priority:
#   1. SPIRV_TESTER_GLSLANG_PATH: user-specified directory, always wins
#   2. FetchContent: if SPIRV_TESTER_FETCH_GLSLANG is ON (default)
#   3. find_program: system PATH, last resort
# ---------------------------------------------------------------------------
set(SPIRV_TESTER_GLSLANG_PATH "" CACHE PATH
    "Path to a local glslang installation directory (bin/glslang[.exe] must exist inside).")
option(SPIRV_TESTER_FETCH_GLSLANG
    "Fetch glslang via FetchContent if not found via SPIRV_TESTER_GLSLANG_PATH"
    ON)

if(SPIRV_TESTER_GLSLANG_PATH)
    # User explicitly pointed us at a glslang installation. Use it and skip everything else.
    if(WIN32)
        set(GLSLANG_EXE "${SPIRV_TESTER_GLSLANG_PATH}/bin/glslang.exe")
    else()
        set(GLSLANG_EXE "${SPIRV_TESTER_GLSLANG_PATH}/bin/glslang")
    endif()
    if(NOT EXISTS "${GLSLANG_EXE}")
        message(FATAL_ERROR
            "SPIRV_TESTER_GLSLANG_PATH is set to '${SPIRV_TESTER_GLSLANG_PATH}' "
            "but no glslang executable was found at '${GLSLANG_EXE}'.")
    endif()
    message(STATUS "Using user-provided glslang: ${GLSLANG_EXE}")

elseif(SPIRV_TESTER_FETCH_GLSLANG)
    # Fetch a known-good glslang release.
    set(GLSLANG_VERSION "16.5.0")
    if(WIN32)
        set(GLSLANG_ARCHIVE "glslang-${GLSLANG_VERSION}-windows-x86_64-release.zip")
        set(GLSLANG_SHA256  "06b71298b750268c127f2ee7ae0ef7525e2068120c6c8a3a08b2f58ca6f325ce")
        set(GLSLANG_EXE_RELATIVE "bin/glslang.exe")
    elseif(APPLE)
        set(GLSLANG_ARCHIVE "glslang-${GLSLANG_VERSION}-macos-universal-release.tar.gz")
        set(GLSLANG_SHA256  "0f0b8ae3873d1f182ecd1806cd1a10fee3f9965896a660b7a0bbe6bdd9e1f46d")
        set(GLSLANG_EXE_RELATIVE "bin/glslang")
    else()
        set(GLSLANG_ARCHIVE "glslang-${GLSLANG_VERSION}-linux-x86_64-release.tar.gz")
        set(GLSLANG_SHA256  "b9b1f96acb898a62251b171f7695efcecfc206a530299054071919b06820f657")
        set(GLSLANG_EXE_RELATIVE "bin/glslang")
    endif()
    FetchContent_Declare(
        glslang_binary
        URL "https://github.com/KhronosGroup/glslang/releases/download/${GLSLANG_VERSION}/${GLSLANG_ARCHIVE}"
        URL_HASH SHA256=${GLSLANG_SHA256}
    )
    FetchContent_MakeAvailable(glslang_binary)
    set(GLSLANG_EXE "${glslang_binary_SOURCE_DIR}/${GLSLANG_EXE_RELATIVE}")
    message(STATUS "Using FetchContent glslang: ${GLSLANG_EXE}")

else()
    # Fall back to whatever is on the system PATH.
    find_program(GLSLANG_EXE glslang)
    if(NOT GLSLANG_EXE)
        message(STATUS "glslang not found; GLSL/HLSL tests will not run")
        set(GLSLANG_EXE "")
    else()
        message(STATUS "Using system glslang: ${GLSLANG_EXE}")
    endif()
endif()

# ---------------------------------------------------------------------------
# dxc
#
# Resolution priority:
#   1. SPIRV_TESTER_DXC_PATH: user-specified directory, always wins
#   2. FetchContent: if SPIRV_TESTER_FETCH_DXC is ON (default),
#                     Windows/Linux only (see note below)
#   3. find_program: system PATH, last resort
#
# Note: Microsoft only publishes official dxc release binaries for Windows
# and Linux (x86_64); there is no official macOS build. On macOS,
# FetchContent is skipped regardless of SPIRV_TESTER_FETCH_DXC and we fall
# straight through to the system PATH search.
# ---------------------------------------------------------------------------
set(SPIRV_TESTER_DXC_PATH "" CACHE PATH
    "Path to a local dxc installation directory (bin/dxc[.exe] must exist inside).")
option(SPIRV_TESTER_FETCH_DXC
    "Fetch dxc via FetchContent if not found via SPIRV_TESTER_DXC_PATH (Windows/Linux only; no official macOS binary)"
    ON)

if(SPIRV_TESTER_DXC_PATH)
    # User explicitly pointed us at a dxc installation. Use it and skip everything else.
    if(WIN32)
        set(DXC_EXE "${SPIRV_TESTER_DXC_PATH}/bin/dxc.exe")
    else()
        set(DXC_EXE "${SPIRV_TESTER_DXC_PATH}/bin/dxc")
    endif()
    if(NOT EXISTS "${DXC_EXE}")
        message(FATAL_ERROR
            "SPIRV_TESTER_DXC_PATH is set to '${SPIRV_TESTER_DXC_PATH}' "
            "but no dxc executable was found at '${DXC_EXE}'.")
    endif()
    message(STATUS "Using user-provided dxc: ${DXC_EXE}")

elseif(SPIRV_TESTER_FETCH_DXC AND NOT APPLE)
    # Fetch a known-good dxc release (Windows x64 / Linux x86_64 only).
    set(DXC_TAG "v1.9.2602.24")
    if(WIN32)
        set(DXC_ARCHIVE "dxc_2026_05_27.zip")
        set(DXC_SHA256  "cf658aacf070d3045e31b8f1f8a696c2945f37c1095019481ef7c513368db3b4")
        set(DXC_EXE_RELATIVE "bin/x64/dxc.exe")
    else()
        set(DXC_ARCHIVE "linux_dxc_2026_05_26.x86_64.tar.gz")
        set(DXC_SHA256  "928b3e9986d11dc4279050e02340950c29bcbd1e5efb9d3ded9669dade37639d")
        set(DXC_EXE_RELATIVE "bin/dxc")
    endif()
    FetchContent_Declare(
        dxc_binary
        URL "https://github.com/microsoft/DirectXShaderCompiler/releases/download/${DXC_TAG}/${DXC_ARCHIVE}"
        URL_HASH SHA256=${DXC_SHA256}
    )
    FetchContent_MakeAvailable(dxc_binary)
    set(DXC_EXE "${dxc_binary_SOURCE_DIR}/${DXC_EXE_RELATIVE}")
    message(STATUS "Using FetchContent dxc: ${DXC_EXE}")

else()
    # Fall back to whatever is on the system PATH. This is also the path
    # always taken on macOS (see note above).
    find_program(DXC_EXE dxc)
    if(NOT DXC_EXE)
        message(STATUS "dxc not found; HLSL tests will not run")
        set(DXC_EXE "")
    else()
        message(STATUS "Using system dxc: ${DXC_EXE}")
    endif()
endif()

# ---------------------------------------------------------------------------
# All three frontend compilers are optional individually, but at least one
# is needed for any tests to actually run. Warn (don't fail configure) if
# none were found.
# ---------------------------------------------------------------------------
if(NOT SLANG_EXE AND NOT GLSLANG_EXE AND NOT DXC_EXE)
    message(WARNING
        "No shader compilers were found (slang, glslang, dxc). "
        "No tests will be able to run.\n"
        "To fix this, either:\n"
        "  - Install at least one of slang, glslang, or dxc and ensure it's on your PATH\n"
        "  - Set SPIRV_TESTER_SLANG_PATH / SPIRV_TESTER_GLSLANG_PATH / SPIRV_TESTER_DXC_PATH to an existing installation\n"
        "  - Enable SPIRV_TESTER_FETCH_SLANG / SPIRV_TESTER_FETCH_GLSLANG / SPIRV_TESTER_FETCH_DXC (default: ON, "
        "though FETCH_DXC has no effect on macOS, see note above)")
endif()

# ---------------------------------------------------------------------------
# FileCheck (built from effcee)
# ---------------------------------------------------------------------------
add_subdirectory(FileCheck)

# FileCheck goes to bin/ for each configuration, as the in-tree SPIRV-Tools
# tools do.
set_target_properties(FileCheck PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "$<1:${CMAKE_BINARY_DIR}/bin>")
set(FILECHECK_EXE "${CMAKE_BINARY_DIR}/bin/FileCheck${CMAKE_EXECUTABLE_SUFFIX}")

# ---------------------------------------------------------------------------
# Generate the lit site configuration into the build directory.
# Each tool path is the same for all configurations, so configure_file is
# sufficient. With a multi-config generator, the configuration that was built
# last supplies the tools. Use one build folder for each configuration.
# ---------------------------------------------------------------------------
configure_file(tests/lit.site.cfg.py.in tests/lit.site.cfg.py @ONLY)

# bin/lit runs the fetched lit with this build's site configuration, also when
# you name a test by its path in the source tree.
configure_file(tests/lit.in "${CMAKE_BINARY_DIR}/bin/lit" @ONLY
    FILE_PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE
                     GROUP_READ GROUP_EXECUTE
                     WORLD_READ WORLD_EXECUTE
)

# ---------------------------------------------------------------------------
# The check-all target builds the tools and runs the suite. ctest runs the same
# command as one test. abseil has a target named check, so this target has the
# LLVM name check-all. SPIRV_TESTER_LIT_ARGS has the same default as
# LLVM_LIT_ARGS in LLVM.
# ---------------------------------------------------------------------------
set(SPIRV_TESTER_LIT_ARGS "-sv" CACHE STRING
    "Arguments that the check-all target and ctest give to lit, divided by spaces")
separate_arguments(_lit_args NATIVE_COMMAND "${SPIRV_TESTER_LIT_ARGS}")
set(_lit_command
    "${Python3_EXECUTABLE}" "${CMAKE_BINARY_DIR}/bin/lit" ${_lit_args}
    "${CMAKE_BINARY_DIR}/tests")

add_custom_target(check-all
    COMMAND ${_lit_command}
    USES_TERMINAL
    COMMENT "Running the lit tests")
add_dependencies(check-all FileCheck)
if(TARGET spirv-dis)
    add_dependencies(check-all spirv-dis spirv-opt spirv-val)
endif()

add_test(NAME lit COMMAND ${_lit_command})
