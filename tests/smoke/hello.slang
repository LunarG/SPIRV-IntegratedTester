// RUN: %slangc %s -target spirv -g -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc

// This test asserts that the lit setup works from end to end. It compiles a
// minimal compute shader with debug information and disassembles the output.

// The compiler emits a DebugCompilationUnit for the module.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugCompilationUnit

[shader("compute")]
[numthreads(1, 1, 1)]
void main() {
}
