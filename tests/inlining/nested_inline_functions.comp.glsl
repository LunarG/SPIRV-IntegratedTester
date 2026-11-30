// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: glslang

// This test asserts that two nested calls stay real calls. Each function keeps
// its own scope.
//
// main calls Bar, and Bar calls Foo.
// glslang does not inline, so Bar and Foo stay separate functions.

// In DebugFunction, the two wildcard operands after Name are Type and Source.
// Line comes next.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[Y_NAME:%[0-9]+]] = OpString "y"
// CHECK-DAG: [[BAR_NAME:%[0-9]+]] = OpString "Bar"
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[BAR:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[BAR_NAME]] {{%[0-9]+ %[0-9]+}} [[BAR_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[Y:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[Y_NAME]] {{%[0-9]+}}

// No DebugInlinedAt exists.
// CHECK-NOT: {{%[0-9]+ = OpExtInst .* DebugInlinedAt}}

// main calls Bar with a real OpFunctionCall.
// CHECK: OpFunctionCall %uint %Bar

// Each function starts with its own scope, on its declaration line. The
// DebugDeclare of each parameter names that parameter. Bar calls Foo with a
// real OpFunctionCall.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare [[X]] %x
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[BAR]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[BAR_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare [[Y]] %y
// CHECK: OpFunctionCall %uint %Foo

#version 450
layout(set = 0, binding = 0, std430) readonly buffer Buffer0 { uint buffer0[]; };
layout(set = 0, binding = 1, std430) buffer Result { uint result[]; };

uint Foo(uint x) {
    return x * 2;
}

uint Bar(uint y) {
    return Foo(y) + 1;
}

void main() {
    uint a = buffer0[0];
    result[0] = Bar(a);
}
