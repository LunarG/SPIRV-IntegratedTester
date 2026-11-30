// RUN: %slangc %s -target spirv -g -O0 -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc

// This test asserts that each call of Foo stays a real call, under the scope
// and the line of its own arm.
//
// With -O0, Slang does not inline, so Foo stays a separate function.

// The declarations of `b` and `c` sit on the two call lines. In
// DebugLocalVariable, the two wildcard operands after Name are Type and
// Source. Line, Column, and Parent come next.
// Slang emits no block for an arm, so Parent is the DebugFunction of the
// caller.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[B_NAME:%[0-9]+]] = OpString "b"
// CHECK-DAG: [[C_NAME:%[0-9]+]] = OpString "c"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[B:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[B_NAME]] {{%[0-9]+ %[0-9]+}} [[THEN_LINE:%uint_[0-9]+]] {{%uint_[0-9]+}} [[THEN_SCOPE:%[0-9]+]]
// CHECK-DAG: [[C:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[C_NAME]] {{%[0-9]+ %[0-9]+}} [[ELSE_LINE:%uint_[0-9]+]] {{%uint_[0-9]+}} [[ELSE_SCOPE:%[0-9]+]]

// No DebugInlinedAt exists.
// CHECK-NOT: {{%[0-9]+ = OpExtInst .* DebugInlinedAt}}

// Each arm starts with the scope of that arm, on its call line. The call is a
// real OpFunctionCall, and the local of the arm holds its result.
// CHECK: OpBranchConditional {{%[0-9]+}} [[THEN_LABEL:%[a-zA-Z_0-9]+]] [[ELSE_LABEL:%[a-zA-Z_0-9]+]]
// CHECK: [[THEN_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[THEN_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[THEN_LINE]]
// CHECK: [[THEN_RESULT:%[a-zA-Z_0-9]+]] = OpFunctionCall %uint
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[B]] [[THEN_RESULT]]
// CHECK: [[ELSE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[ELSE_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[ELSE_LINE]]
// CHECK: [[ELSE_RESULT:%[a-zA-Z_0-9]+]] = OpFunctionCall %uint
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[C]] [[ELSE_RESULT]]

// Foo has its own scope. On entry, the line is the declaration line of Foo,
// and the DebugValue of `x` names the parameter.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] %x

StructuredBuffer<uint> buffer0;
RWStructuredBuffer<uint> result;

uint Foo(uint x) {
    return x * 2;
}

[shader("compute")]
[numthreads(1,1,1)]
void computeMain(uint3 threadId : SV_DispatchThreadID)
{
    uint a = buffer0[0];
    if (a > 10) {
        uint b = Foo(a);
        result[0] = b;
    } else {
        uint c = Foo(a);
        result[0] = c + 1;
    }
}
