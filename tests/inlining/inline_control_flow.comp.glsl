// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: glslang

// This test asserts that the two returns of Foo keep different lines.
//
// glslang does not inline, so Foo stays a separate function. Foo has an early
// return inside an if statement, and a second return after the if statement. A
// debugger that steps through Foo must be able to tell which return it is on.

// The Line operand of the DebugFunction of Foo is the declaration line of Foo.
// The Line operand of the DebugLexicalBlock of the if statement is the line of
// the early return.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[IF_BLOCK:%[0-9]+]] = OpExtInst {{.*}} DebugLexicalBlock {{%[0-9]+}} [[TRUE_LINE:%uint_[0-9]+]] {{%uint_[0-9]+}} [[FOO]]

// No DebugInlinedAt exists.
// CHECK-NOT: {{%[0-9]+ = OpExtInst .* DebugInlinedAt}}

// Foo has its own scope. On entry, the line is the declaration line of Foo. The
// DebugDeclare of `x` names the parameter. The next line is the line of the
// condition.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare [[X]] %x
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[COND_LINE:%uint_[0-9]+]]
// CHECK: OpBranchConditional {{%[0-9]+}} [[TRUE_LABEL:%[a-zA-Z_0-9]+]] [[FALSE_LABEL:%[a-zA-Z_0-9]+]]

// The early return has its own line.
// CHECK: [[TRUE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[IF_BLOCK]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[TRUE_LINE]]

// The second return reports none of the line of the early return, the line of
// the condition, and the declaration line of Foo.
// CHECK: [[FALSE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}}
// CHECK-NOT: DebugLine {{%[0-9]+}} [[TRUE_LINE]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[COND_LINE]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: OpReturnValue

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
