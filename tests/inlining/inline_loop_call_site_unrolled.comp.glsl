// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: glslang

// This test asserts that the loop stays a loop with its Unroll hint, and that
// the call of Foo stays a real call. Foo keeps its own scope.
//
// glslang does not inline and does not unroll.

// In DebugFunction, the two wildcard operands after Name are Type and Source.
// Line comes next.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[I_NAME:%[0-9]+]] = OpString "i"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[I:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[I_NAME]] {{%[0-9]+}}

// No DebugInlinedAt exists.
// CHECK-NOT: {{%[0-9]+ = OpExtInst .* DebugInlinedAt}}

// The DebugDeclare of `i` names the loop counter. The loop keeps the Unroll
// hint, and its body calls Foo with a real OpFunctionCall.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare [[I]] %i
// CHECK: OpLoopMerge {{%[a-zA-Z_0-9]+ %[a-zA-Z_0-9]+}} Unroll
// CHECK: OpFunctionCall %uint %Foo

// Foo has its own scope. On entry, the line is the declaration line of Foo,
// and the DebugDeclare of `x` names the parameter.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare [[X]] %x

#version 450
#extension GL_EXT_control_flow_attributes : require
layout(set = 0, binding = 0, std430) readonly buffer Buffer0 { uint buffer0[]; };
layout(set = 0, binding = 1, std430) buffer Result { uint result[]; };

uint Foo(uint x) {
    return x * 2;
}

void main() {
    [[unroll]]
    for (uint i = 0; i < 2; i++) {
        result[i] = Foo(buffer0[i]);
    }
}
