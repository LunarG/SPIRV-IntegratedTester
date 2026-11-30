// RUN: %slangc %s -target spirv -g -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc

// This test asserts that each inlined call of Foo keeps its own call site.
//
// This shader is the Slang restatement of
// inline_conditional_call_site_optimized.comp.glsl.
//
// The shader calls Foo one time in each arm of an if statement. Slang inlines
// both calls. Both calls use the same argument, so only the debug information
// can tell the two inlined copies apart.
//
// A compiler can emit one DebugInlinedAt for both calls. Such a compiler makes
// a step through the else arm report the line of the if arm.

// The declarations of `b` and `c` sit on the two call lines. The three
// wildcard operands of DebugLocalVariable are Name, Type, and Source. The
// next operand is Line. This test also captures the declaration line of Foo
// from its DebugFunction. There, the Name operand is [[FOO_NAME]], and the two
// wildcard operands are Type and Source.
//
// These three declarations can match in any order.
// CHECK: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: %b = OpExtInst {{.*}} DebugLocalVariable {{%[0-9]+ %[0-9]+ %[0-9]+}} [[THEN_LINE:%uint_[0-9]+]]
// CHECK-DAG: {{%[0-9]+}} = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: %c = OpExtInst {{.*}} DebugLocalVariable {{%[0-9]+ %[0-9]+ %[0-9]+}} [[ELSE_LINE:%uint_[0-9]+]]

// There are two DebugInlinedAt instructions, one for each call line.
// CHECK: [[CALL_THEN:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[THEN_LINE]]
// CHECK: [[CALL_ELSE:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[ELSE_LINE]]

// The shader loads `a` one time, before the if statement. This test captures
// that value from the DebugValue of `a`.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue %a [[A_VAL:%[0-9]+]]

// Each arm starts with a DebugScope that names the DebugInlinedAt of that arm.
// The next instruction moves the line to the declaration line of Foo, so a
// step into the call enters Foo. In the inlined copy, the parameter `x` holds
// the value of `a`. Both copies report the same line for the body of Foo.
// After the copy, the arm returns to its own call line, and the local of the
// arm holds the result of the copy.
// CHECK: OpBranchConditional {{%[0-9]+}} [[THEN_LABEL:%[0-9]+]] [[ELSE_LABEL:%[0-9]+]]
// CHECK: [[THEN_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL_THEN]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue %x [[A_VAL]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_BODY_LINE:%uint_[0-9]+]]
// CHECK: [[THEN_RESULT:%[0-9]+]] = OpIMul %uint [[A_VAL]] %uint_2
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[THEN_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue %b [[THEN_RESULT]]
// CHECK: [[ELSE_LABEL]] = OpLabel
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope {{%[0-9]+}} [[CALL_ELSE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue %x [[A_VAL]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_BODY_LINE]]
// CHECK: [[ELSE_RESULT:%[0-9]+]] = OpIMul %uint [[A_VAL]] %uint_2
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[ELSE_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue %c [[ELSE_RESULT]]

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
