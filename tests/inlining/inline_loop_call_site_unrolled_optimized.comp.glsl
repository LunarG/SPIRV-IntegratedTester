// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_opt %t.spv -O -o %t.opt.spv
// RUN: %spirv_dis %t.opt.spv | %check %s
// REQUIRES: glslang

// This test asserts that each unrolled copy of the one call of Foo has its own
// value of `x`, and that both copies report the same call line.
//
// glslang does not inline. spirv-opt unrolls the loop in full, and inlines
// Foo into each unrolled iteration.

// These names and declarations can match in any order.
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[I_NAME:%[0-9]+]] = OpString "i"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[I:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[I_NAME]] {{%[0-9]+}}

// This test takes the call line from the DebugInlinedAt.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugInlinedAt [[CALL_LINE:%uint_[0-9]+]]

// In copy k, `i` holds k, and the copy loads buffer0[k]. The copy runs under
// the scope of Foo, and `x` holds the loaded value. At the multiply, the line
// has left the call line. Right after the multiply, the scope returns to the
// caller, on the call line. After the last copy, `i` holds 2.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[I]] %uint_0
// CHECK: [[IN0:%[0-9]+]] = OpAccessChain {{.*}} %_ %int_0 %uint_0
// CHECK-NEXT: [[BUF0:%[0-9]+]] = OpLoad %uint [[IN0]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] {{%[0-9]+}}
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[BUF0]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: OpIMul %uint [[BUF0]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[I]] %uint_1
// CHECK: [[IN1:%[0-9]+]] = OpAccessChain {{.*}} %_ %int_0 %uint_1
// CHECK-NEXT: [[BUF1:%[0-9]+]] = OpLoad %uint [[IN1]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] {{%[0-9]+}}
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[BUF1]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: OpIMul %uint [[BUF1]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[I]] %uint_2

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
