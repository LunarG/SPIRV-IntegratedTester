// RUN: %slangc %s -target spirv -g -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc

// This test asserts that each inlined call of Foo keeps its own call site, and
// that the parameter of Foo holds the argument of each call.
//
// The shader calls Foo two times, from two lines. Slang inlines both calls.

// In DebugLocalVariable, the four wildcard operands after Name are Type,
// Source, Line, and Column. Parent comes next. The Parent of `a` is the scope
// of the caller.
//
// This test captures the declaration line of Foo from its DebugFunction. The
// two wildcard operands there are Type and Source.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[A_NAME:%[0-9]+]] = OpString "a"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[A:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[A_NAME]] {{%[0-9]+ %[0-9]+ %uint_[0-9]+ %uint_[0-9]+}} [[MAIN_SCOPE:%[0-9]+]]
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}

// There are two DebugInlinedAt instructions, one for each call. Each one names
// the scope of the caller.
// CHECK: [[CALL1:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL1_LINE:%uint_[0-9]+]] [[MAIN_SCOPE]]
// CHECK: [[CALL2:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL2_LINE:%uint_[0-9]+]] [[MAIN_SCOPE]]

// The shader loads `a` one time. This test captures that value from the
// DebugValue of `a`.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[A]] [[A_VAL:%[0-9]+]]

// In the first inlined copy, the scope is Foo under the first DebugInlinedAt,
// and `x` holds the value of `a`. The first line in the copy is the declaration
// line of Foo. After the copy, the scope returns to the caller, on the first
// call line.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] [[CALL1]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[A_VAL]]
// CHECK: OpIMul %uint [[A_VAL]] %uint_2
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[MAIN_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL1_LINE]]

// The second inlined copy is the same, under the second DebugInlinedAt. There,
// `x` holds the value of `a + 1`. The first line in the copy is again the
// declaration line of Foo.
// CHECK: [[ARG2:%[0-9]+]] = OpIAdd %uint [[A_VAL]] %uint_1
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] [[CALL2]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[ARG2]]
// CHECK: OpIMul %uint [[ARG2]] %uint_2
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[MAIN_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL2_LINE]]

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
    result[0] = Foo(a);
    result[1] = Foo(a + 1);
}
