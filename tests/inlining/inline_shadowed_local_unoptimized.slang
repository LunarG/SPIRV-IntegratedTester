// RUN: %slangc %s -target spirv -g -O0 -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc

// This test asserts that the two locals named `scale` stay distinct, each in
// the scope of its own function. Foo declares one, and its caller declares one.
// With -O0, Slang does not inline, so Foo stays a separate function.

// Both locals share the name string "scale". The Parent operand tells them
// apart. In DebugLocalVariable, the four wildcard operands after Name are Type,
// Source, Line, and Column. Parent comes next. The Parent of each local is its
// function.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[MAIN_NAME:%[0-9]+]] = OpString "computeMain"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[SCALE_NAME:%[0-9]+]] = OpString "scale"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[MAIN:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[MAIN_NAME]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+ %[0-9]+ %uint_[0-9]+ %uint_[0-9]+}} [[FOO]]
// CHECK-DAG: [[SCALE_CALLEE:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[SCALE_NAME]] {{%[0-9]+ %[0-9]+ %uint_[0-9]+ %uint_[0-9]+}} [[FOO]]
// CHECK-DAG: [[SCALE_CALLER:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[SCALE_NAME]] {{%[0-9]+ %[0-9]+ %uint_[0-9]+ %uint_[0-9]+}} [[MAIN]]

// No DebugInlinedAt exists.
// CHECK-NOT: {{%[0-9]+ = OpExtInst .* DebugInlinedAt}}

// In the scope of computeMain, the `scale` of the caller holds 3, and
// computeMain calls Foo with a real OpFunctionCall.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[MAIN]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[SCALE_CALLER]] %uint_3
// CHECK: OpFunctionCall %uint %Foo

// Foo has its own scope. On entry, the line is the declaration line of Foo. The
// debug information binds the parameter `x`, and the `scale` of Foo holds 5.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] %x
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[SCALE_CALLEE]] %uint_5

StructuredBuffer<uint> buffer0;
RWStructuredBuffer<uint> result;

uint Foo(uint x) {
    uint scale = 5;
    return x * scale;
}

[shader("compute")]
[numthreads(1,1,1)]
void computeMain(uint3 threadId : SV_DispatchThreadID)
{
    uint scale = 3;
    result[0] = Foo(buffer0[0]) + scale;
}
