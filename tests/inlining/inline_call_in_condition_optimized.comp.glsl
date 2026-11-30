// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_opt %t.spv -O -o %t.opt.spv
// RUN: %spirv_dis %t.opt.spv | %check %s
// REQUIRES: glslang

// This test asserts that the inlined call in the condition of an if statement
// belongs to the scope that holds the if statement, and not to either arm.
//
// The shader calls Foo in the condition only. spirv-opt inlines Foo there,
// above the branch, so the inlined copy runs on every path.

// In DebugLocalVariable, the two wildcard operands after Name are Type and
// Source. Line, Column, and Parent come next. The Parent of `a` is the scope
// that holds the if statement. The declarations of `b` and `c` give the line
// and the scope of each arm.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[A_NAME:%[0-9]+]] = OpString "a"
// CHECK-DAG: [[B_NAME:%[0-9]+]] = OpString "b"
// CHECK-DAG: [[C_NAME:%[0-9]+]] = OpString "c"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[A:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[A_NAME]] {{%[0-9]+ %[0-9]+}} {{%uint_[0-9]+ %uint_[0-9]+}} [[OUTER:%[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[B:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[B_NAME]] {{%[0-9]+ %[0-9]+}} [[THEN_LINE:%uint_[0-9]+]] {{%uint_[0-9]+}} [[THEN_SCOPE:%[0-9]+]]
// CHECK-DAG: [[C:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[C_NAME]] {{%[0-9]+ %[0-9]+}} [[ELSE_LINE:%uint_[0-9]+]] {{%uint_[0-9]+}} [[ELSE_SCOPE:%[0-9]+]]

// There is one DebugInlinedAt for the call. Its Scope is the scope of `a`.
// CHECK: [[CALL:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL_LINE:%uint_[0-9]+]] [[OUTER]]
// CHECK-NOT: {{%[0-9]+ = OpExtInst .* DebugInlinedAt}}

// The shader loads `a` one time. This test captures that value from the
// DebugValue of `a`.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[A]] [[A_VAL:%[0-9]+]]

// The inlined copy comes before the branch. It starts with a DebugScope that
// names the DebugInlinedAt, on the line of the condition. The parameter `x`
// holds the value of `a`. Inside the copy, the line leaves the line of the
// condition.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[A_VAL]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpIMul %uint [[A_VAL]] %uint_2

// Right after the copy, the scope returns to the scope of `a`, on the line of
// the condition. The branch comes after that.
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[OUTER]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: OpBranchConditional {{%[0-9]+}} [[THEN_LABEL:%[0-9]+]] [[ELSE_LABEL:%[0-9]+]]

// Each arm starts with its own scope, on its own line. The local of the arm
// holds the value that the arm computes from `a`.
// CHECK: [[THEN_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[THEN_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[THEN_LINE]]
// CHECK: [[B_VAL:%[a-zA-Z_0-9]+]] = OpIMul %uint [[A_VAL]] %uint_3
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[B]] [[B_VAL]]
// CHECK: [[ELSE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[ELSE_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[ELSE_LINE]]
// CHECK: [[C_VAL:%[a-zA-Z_0-9]+]] = OpIAdd %uint [[A_VAL]] %uint_1
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[C]] [[C_VAL]]

#version 450
layout(set = 0, binding = 0, std430) readonly buffer Buffer0 { uint buffer0[]; };
layout(set = 0, binding = 1, std430) buffer Result { uint result[]; };

uint Foo(uint x) {
    return x * 2;
}

void main() {
    uint a = buffer0[0];
    if (Foo(a) > 10) {
        uint b = a * 3;
        result[0] = b;
    } else {
        uint c = a + 1;
        result[0] = c;
    }
}
