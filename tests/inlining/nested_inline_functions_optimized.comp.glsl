// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_opt %t.spv -O -o %t.opt.spv
// RUN: %spirv_dis %t.opt.spv | %check %s
// REQUIRES: glslang

// This test asserts that two nested inlined calls form one call stack.
//
// main calls Bar, and Bar calls Foo. glslang does not inline. spirv-opt
// inlines both calls.

// In DebugLocalVariable, the four wildcard operands after Name are Type,
// Source, Line, and Column. Parent comes next. The Parent operand of `a` is
// the scope of main.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[A_NAME:%[0-9]+]] = OpString "a"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[Y_NAME:%[0-9]+]] = OpString "y"
// CHECK-DAG: [[BAR_NAME:%[0-9]+]] = OpString "Bar"
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[A:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[A_NAME]] {{%[0-9]+ %[0-9]+ %uint_[0-9]+ %uint_[0-9]+}} [[MAIN_SCOPE:%[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[Y:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[Y_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[BAR:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[BAR_NAME]]
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]]

// There are two DebugInlinedAt instructions. The Inlined operand of the call
// of Foo names the DebugInlinedAt of Bar. That operand makes the two calls
// one call stack.
// CHECK: [[CALL_BAR:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL_BAR_LINE:%uint_[0-9]+]] [[MAIN_SCOPE]]
// CHECK: [[CALL_FOO:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL_FOO_LINE:%uint_[0-9]+]] [[BAR]] [[CALL_BAR]]

// The shader loads `a` one time. This test captures that value from the
// DebugValue of `a`.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[A]] [[A_VAL:%[0-9]+]]

// Each inlined body starts with a DebugScope that names its function and its
// DebugInlinedAt. The next instruction puts the line on the line of
// the call.
// Each parameter holds the value of `a`. At the multiply, the line has left
// the call line of Foo.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[BAR]] [[CALL_BAR]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_BAR_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[Y]] [[A_VAL]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] [[CALL_FOO]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[A_VAL]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[CALL_FOO_LINE]]
// CHECK: OpIMul %uint [[A_VAL]]

// After each return, the scope and the line go back to the caller, on the
// line of the call.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[BAR]] [[CALL_BAR]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[MAIN_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_BAR_LINE]]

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
