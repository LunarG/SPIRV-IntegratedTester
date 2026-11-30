// RUN: %dxc %s -spirv -T cs_6_0 -E computeMain -Zi -fspv-debug=vulkan-with-source -Fo %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: dxc

// This test asserts that each inlined call of Foo keeps its own call site.
//
// This shader is the HLSL restatement of
// inline_conditional_call_site_optimized.comp.glsl.
//
// The shader calls Foo one time in each arm of an if statement. dxc inlines
// both calls. Both calls use the same argument, so only the debug information
// can tell the two inlined copies apart.
//
// A compiler can emit one DebugInlinedAt for both calls. Such a compiler makes
// a step through the else arm report the line of the if arm.
//
// dxc emits a DebugLexicalBlock for each arm. Each DebugInlinedAt must name
// the block of its own arm.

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
// the value of `a`. The scope then moves into the body block of Foo, under the
// same DebugInlinedAt. Both copies report the same line for the body of Foo.
// After the copy, the scope returns to the block of the arm, on its call line,
// and the local of the arm holds the result of the copy.
// CHECK: OpBranchConditional {{%[0-9]+}} [[THEN_LABEL:%[0-9]+]] [[ELSE_LABEL:%[0-9]+]]
// CHECK: [[THEN_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL_THEN]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[THEN_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[A_VAL]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL_THEN]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_BODY_LINE:%uint_[0-9]+]]
// CHECK: [[THEN_RESULT:%[0-9]+]] = OpIMul %uint [[A_VAL]] %uint_2
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[THEN_BLOCK]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[THEN_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[B]] [[THEN_RESULT]]
// CHECK: [[ELSE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL_ELSE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[ELSE_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[A_VAL]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL_ELSE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_BODY_LINE]]
// CHECK: [[ELSE_RESULT:%[0-9]+]] = OpIMul %uint [[A_VAL]] %uint_2
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[ELSE_BLOCK]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[ELSE_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[C]] [[ELSE_RESULT]]

StructuredBuffer<uint> buffer0;
RWStructuredBuffer<uint> result;

uint Foo(uint x) {
    return x * 2;
}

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
