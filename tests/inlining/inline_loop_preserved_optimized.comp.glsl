// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_opt %t.spv -O -o %t.opt.spv
// RUN: %spirv_dis %t.opt.spv | %check %s
// REQUIRES: glslang

// This test asserts that the debug information describes a loop that the shader
// asks to keep, with [[dont_unroll]], and a call of Foo inside it.
//
// The loop stays a loop. spirv-opt inlines Foo inside the loop body.

// These names and declarations can match in any order.
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[I_NAME:%[0-9]+]] = OpString "i"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}}
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[I:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[I_NAME]] {{%[0-9]+}}

// This test captures the line and the scope of the DebugInlinedAt of the call.
// CHECK: [[CALL:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL_LINE:%uint_[0-9]+]] [[CALL_SCOPE:%[0-9]+]]

// Before the loop, `i` holds its initial value.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[I]] %uint_0

// The loop carries `i` in an OpPhi, with the initial constant as the value from
// outside the loop. The DebugValue of `i` names that phi, so a debugger reads
// the value of the current iteration.
// CHECK: [[PHI:%[0-9]+]] = OpPhi %uint %uint_0
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[I]] [[PHI]]

// The loop is still a loop. The DontUnroll loop control carries the request of
// the shader.
// CHECK: OpLoopMerge {{%[0-9]+}} {{%[0-9]+}} DontUnroll

// In the loop body, the line is the line of the call. The inlined copy then
// starts with a DebugScope that names Foo and the DebugInlinedAt. The parameter
// `x` holds the value that Foo multiplies. Inside the copy, the line leaves the
// line of the call.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] [[CALL]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[X_VAL:%[0-9]+]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpIMul %uint [[X_VAL]] %uint_2

// Right after the copy, the scope returns to the scope of the call, on the line
// of the call.
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[CALL_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]

// At the end of the body, the shader increments `i`. The DebugValue of `i`
// names the incremented value.
// CHECK: [[NEXT:%[a-zA-Z_0-9]+]] = OpIAdd %uint [[PHI]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[I]] [[NEXT]]

#version 450
#extension GL_EXT_control_flow_attributes : require
layout(set = 0, binding = 0, std430) readonly buffer Buffer0 { uint buffer0[]; };
layout(set = 0, binding = 1, std430) buffer Result { uint result[]; };

uint Foo(uint x) {
    return x * 2;
}

void main() {
    [[dont_unroll]]
    for (uint i = 0; i < 2; i++) {
        result[i] = Foo(buffer0[i]);
    }
}
