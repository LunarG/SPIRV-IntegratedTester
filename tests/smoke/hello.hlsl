// RUN: %dxc %s -spirv -T cs_6_0 -E main -Zi -fspv-debug=vulkan-with-source -Fo %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: dxc

// This test asserts that the lit setup works from end to end with dxc. It
// compiles a minimal compute shader with debug information and disassembles
// the output.

// The compiler emits a DebugCompilationUnit for the module.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugCompilationUnit

[numthreads(1, 1, 1)]
void main() {
}
