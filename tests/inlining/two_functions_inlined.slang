// RUN: %slangc %s -target spirv -g -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc

// This test asserts that the inlined calls of two different functions keep
// their own callee and their own call site.
//
// The shader calls Foo and Bar one time each, from two lines. Slang inlines
// both calls.

// In DebugLocalVariable, the four wildcard operands after Name are Type,
// Source, Line, and Column. Parent comes next. The Parent of `a` is the scope
// of the caller.
//
// This test captures the declaration line of each callee from its
// DebugFunction. The two wildcard operands there are Type and Source.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[A_NAME:%[0-9]+]] = OpString "a"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[Y_NAME:%[0-9]+]] = OpString "y"
// CHECK-DAG: [[A:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[A_NAME]] {{%[0-9]+ %[0-9]+ %uint_[0-9]+ %uint_[0-9]+}} [[MAIN_SCOPE:%[0-9]+]]
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[BAR_NAME:%[0-9]+]] = OpString "Bar"
// CHECK-DAG: [[BAR:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[BAR_NAME]] {{%[0-9]+ %[0-9]+}} [[BAR_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[Y:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[Y_NAME]] {{%[0-9]+}}

// There are two DebugInlinedAt instructions, one for each call. Each one names
// the scope of the caller.
// CHECK: [[CALL_FOO:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL_FOO_LINE:%uint_[0-9]+]] [[MAIN_SCOPE]]
// CHECK: [[CALL_BAR:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL_BAR_LINE:%uint_[0-9]+]] [[MAIN_SCOPE]]

// The shader loads `a` one time. This test captures that value from the
// DebugValue of `a`.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[A]] [[A_VAL:%[0-9]+]]

// Each inlined copy runs in the scope of its own callee, under its own
// DebugInlinedAt. The first line in the copy is the declaration line of that
// callee. The parameter holds the value of `a`, and the body computes the
// result of that callee. After the copy, the scope returns to the caller, on
// the call line.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] [[CALL_FOO]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[A_VAL]]
// CHECK: OpIMul %uint [[A_VAL]] %uint_2
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[MAIN_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[BAR]] [[CALL_BAR]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[BAR_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[Y]] [[A_VAL]]
// CHECK: OpIAdd %uint [[A_VAL]] %uint_100
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[MAIN_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_BAR_LINE]]

StructuredBuffer<uint> buffer0;
RWStructuredBuffer<uint> result;

uint Foo(uint x) {
    return x * 2;
}

uint Bar(uint y) {
    return y + 100;
}

[shader("compute")]
[numthreads(1,1,1)]
void computeMain(uint3 threadId : SV_DispatchThreadID)
{
    uint a = buffer0[0];
    result[0] = Foo(a);
    result[1] = Bar(a);
}
