// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_opt %t.spv -O -o %t.opt.spv
// RUN: %spirv_dis %t.opt.spv | %check %s
// REQUIRES: glslang

// This test asserts that each inlined call of Foo keeps its own call site.
//
// glslang does not inline. spirv-opt inlines Foo into both arms of an if
// statement. Both calls use the same argument, so only the debug information
// can tell the two inlined copies apart.
//
// A compiler can emit one DebugInlinedAt for both calls. Such a compiler makes
// a step through the else arm report the line of the if arm.
//
// glslang emits a DebugLexicalBlock for each arm. Each DebugInlinedAt must
// name the block of its own arm.

// The declarations of `b` and `c` sit on the two call lines. In
// DebugLocalVariable, the two wildcard operands after Name are Type and
// Source. Line, Column, and Parent come next. Parent is the DebugLexicalBlock
// of the arm.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[A_NAME:%[0-9]+]] = OpString "a"
// CHECK-DAG: [[B_NAME:%[0-9]+]] = OpString "b"
// CHECK-DAG: [[C_NAME:%[0-9]+]] = OpString "c"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[A:%[0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[A_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[X:%[0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[B:%[0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[B_NAME]] {{%[0-9]+ %[0-9]+}} [[THEN_LINE:%uint_[0-9]+]] {{%uint_[0-9]+}} [[THEN_BLOCK:%[0-9]+]]
// CHECK-DAG: [[C:%[0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[C_NAME]] {{%[0-9]+ %[0-9]+}} [[ELSE_LINE:%uint_[0-9]+]] {{%uint_[0-9]+}} [[ELSE_BLOCK:%[0-9]+]]

// There are two DebugInlinedAt instructions. Each one names the call line and
// the block of its own arm.
// CHECK: [[CALL_THEN:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[THEN_LINE]] [[THEN_BLOCK]]
// CHECK: [[CALL_ELSE:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[ELSE_LINE]] [[ELSE_BLOCK]]

// The shader loads `a` one time, before the if statement. This test captures
// that value from the DebugValue of `a`.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[A]] [[A_VAL:%[0-9]+]]

// Each arm starts with a DebugScope that names the DebugInlinedAt of that arm,
// on the call line of that arm. In the inlined copy, the parameter `x` holds
// the value of `a`. Both copies report the same line for the body of Foo.
// After the copy, the scope returns to the block of the arm, on its call line,
// and the local of the arm holds the result of the copy.
// CHECK: OpBranchConditional {{%[0-9]+}} [[THEN_LABEL:%[0-9]+]] [[ELSE_LABEL:%[0-9]+]]
// CHECK: [[THEN_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL_THEN]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[THEN_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[A_VAL]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_BODY_LINE:%uint_[0-9]+]]
// CHECK: [[THEN_RESULT:%[0-9]+]] = OpIMul %uint [[A_VAL]] %uint_2
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[THEN_BLOCK]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[THEN_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[B]] [[THEN_RESULT]]
// CHECK: [[ELSE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL_ELSE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[ELSE_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[A_VAL]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_BODY_LINE]]
// CHECK: [[ELSE_RESULT:%[0-9]+]] = OpIMul %uint [[A_VAL]] %uint_2
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[ELSE_BLOCK]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[ELSE_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[C]] [[ELSE_RESULT]]

#version 450
layout(set = 0, binding = 0, std430) readonly buffer Buffer0 { uint buffer0[]; };
layout(set = 0, binding = 1, std430) buffer Result { uint result[]; };

uint Foo(uint x) {
    return x * 2;
}

void main() {
    uint a = buffer0[0];
    if (a > 10) {
        uint b = Foo(a);
        result[0] = b;
    } else {
        uint c = Foo(a);
        result[0] = c + 1;
    }
}
