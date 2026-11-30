// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: glslang

// This test asserts that the lit setup works from end to end with glslang. It
// compiles a minimal compute shader with debug information and disassembles
// the output.

// The compiler emits a DebugCompilationUnit for the module.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugCompilationUnit

#version 450

layout(local_size_x = 1, local_size_y = 1, local_size_z = 1) in;

void main() {
}
