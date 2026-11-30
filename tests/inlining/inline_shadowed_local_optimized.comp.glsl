// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_opt %t.spv -O -o %t.opt.spv
// RUN: %spirv_dis %t.opt.spv | %check %s
// REQUIRES: glslang

// This test asserts that the two locals named `scale` stay distinct after
// inlining. Foo declares one, and its caller declares one. glslang does not
// inline. spirv-opt inlines Foo, so both locals live in one function body.

// Both locals share the name string "scale". The Parent operand tells them
// apart. In DebugLocalVariable, the four wildcard operands after Name are Type,
// Source, Line, and Column. Parent comes next. The Parent of each local is its
// function.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[MAIN_NAME:%[0-9]+]] = OpString "main"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[SCALE_NAME:%[0-9]+]] = OpString "scale"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]]
// CHECK-DAG: [[MAIN:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[MAIN_NAME]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+ %[0-9]+ %uint_[0-9]+ %uint_[0-9]+}} [[FOO]]
// CHECK-DAG: [[SCALE_CALLEE:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[SCALE_NAME]] {{%[0-9]+ %[0-9]+}} [[CALLEE_LINE:%uint_[0-9]+]] {{%uint_[0-9]+}} [[FOO]]
// CHECK-DAG: [[SCALE_CALLER:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[SCALE_NAME]] {{%[0-9]+ %[0-9]+ %uint_[0-9]+ %uint_[0-9]+}} [[MAIN]]

// The DebugInlinedAt names the scope of the caller.
// CHECK: [[CALL:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALLER_LINE:%uint_[0-9]+]] [[MAIN]]

// The `scale` of the caller holds 3. The inlined body runs under the scope of
// Foo and the DebugInlinedAt, and `x` holds the argument. On the declaration
// line of its `scale`, the `scale` of Foo holds 5. The multiply uses `x` and 5.
// Right after the inlined body, the scope returns to the caller, on the call
// line.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[SCALE_CALLER]] %uint_3
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] [[CALL]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[X_VAL:%[0-9]+]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALLEE_LINE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[SCALE_CALLEE]] %uint_5
// CHECK: OpIMul %uint [[X_VAL]] %uint_5
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[MAIN]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALLER_LINE]]

#version 450
layout(set = 0, binding = 0, std430) readonly buffer Buffer0 { uint buffer0[]; };
layout(set = 0, binding = 1, std430) buffer Result { uint result[]; };

uint Foo(uint x) {
    uint scale = 5;
    return x * scale;
}

void main() {
    uint scale = 3;
    result[0] = Foo(buffer0[0]) + scale;
}
