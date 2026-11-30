// RUN: %dxc %s -spirv -T cs_6_0 -E computeMain -Od -Zi -fspv-debug=vulkan-with-source -Fo %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: dxc

// This test asserts that the two returns of Foo keep different lines.
//
// With -Od, dxc does not inline, so Foo stays a separate function. Foo has an
// early return inside an if statement, and a second return after the if
// statement. A debugger that steps through Foo must be able to tell which
// return it is on.

// The Line operand of the DebugFunction of Foo is the declaration line of Foo.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}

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
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}}
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[TRUE_LINE:%uint_[0-9]+]]

// The second return reports none of the line of the early return, the line of
// the condition, and the declaration line of Foo.
// CHECK: [[FALSE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}}
// CHECK-NOT: DebugLine {{%[0-9]+}} [[TRUE_LINE]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[COND_LINE]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: OpReturnValue

StructuredBuffer<uint> buffer0;
RWStructuredBuffer<uint> result;

uint Foo(uint x) {
    if (x > 10) {
        return x * 2;
    }
    return x + 1;
}

[numthreads(1,1,1)]
void computeMain(uint3 threadId : SV_DispatchThreadID)
{
    uint a = buffer0[0];
    result[0] = Foo(a);
}
