// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_opt %t.spv -O -o %t.opt.spv
// RUN: %spirv_dis %t.opt.spv | %check %s
// REQUIRES: glslang

// This test asserts that the two returns of Foo keep different lines after
// spirv-opt inlines Foo into its caller.
//
// Foo has an early return inside an if statement, and a second return after the
// if statement. A debugger that steps through the inlined copy must be able to
// tell which return it is on.

// In DebugLocalVariable, the two wildcard operands after Name are Type and
// Source. Line, Column, and Parent come next. The Parent of `a` is the scope of
// the caller. The Line operand of the DebugFunction of Foo is the declaration
// line of Foo. The Line operand of the DebugLexicalBlock of the if statement is
// the line of the early return.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[A_NAME:%[0-9]+]] = OpString "a"
// CHECK-DAG: [[A:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[A_NAME]] {{%[0-9]+ %[0-9]+}} {{%uint_[0-9]+ %uint_[0-9]+}} [[OUTER:%[0-9]+]]
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[IF_BLOCK:%[0-9]+]] = OpExtInst {{.*}} DebugLexicalBlock {{%[0-9]+}} [[TRUE_LINE:%uint_[0-9]+]] {{%uint_[0-9]+}} [[FOO]]

// There is one DebugInlinedAt for the call, in the scope of the caller.
// CHECK: [[CALL:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL_LINE:%uint_[0-9]+]] [[OUTER]]

// The shader loads `a` one time. This test captures that value from the
// DebugValue of `a`.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[A]] [[A_VAL:%[0-9]+]]

// The inlined copy starts with a DebugScope that names the DebugInlinedAt, on
// the line of the call. The parameter `x` holds the value of `a`. At the
// condition of Foo, the line has left the line of the call.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] [[CALL]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[A_VAL]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: OpBranchConditional {{%[0-9]+}} [[TRUE_LABEL:%[0-9]+]] [[FALSE_LABEL:%[0-9]+]]

// The early return has its own line, under the DebugInlinedAt of the call.
// CHECK: [[TRUE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[IF_BLOCK]] [[CALL]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[TRUE_LINE]]

// The second return is under the same DebugInlinedAt. It reports neither the
// line of the early return nor the line of the call. After the copy, the scope
// returns to the scope of the caller, on the line of the call.
// CHECK: [[FALSE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[TRUE_LINE]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[OUTER]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]

#version 450
layout(set = 0, binding = 0, std430) readonly buffer Buffer0 { uint buffer0[]; };
layout(set = 0, binding = 1, std430) buffer Result { uint result[]; };

uint Foo(uint x) {
    if (x > 10) {
        return x * 2;
    }
    return x + 1;
}

void main() {
    uint a = buffer0[0];
    result[0] = Foo(a);
}
