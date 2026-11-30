// RUN: %dxc %s -spirv -T cs_6_0 -E computeMain -Od -Zi -fspv-debug=vulkan-with-source -Fo %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: dxc

// This test asserts that Foo and Bar stay real functions. Each call is a real
// call, and the debug information does not describe an inlined call.
//
// With -Od, dxc does not inline, so Foo and Bar stay separate functions.

// This test captures the declaration line of each callee from its
// DebugFunction. The two wildcard operands there are Type and Source.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[Y_NAME:%[0-9]+]] = OpString "y"
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[BAR_NAME:%[0-9]+]] = OpString "Bar"
// CHECK-DAG: [[BAR:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[BAR_NAME]] {{%[0-9]+ %[0-9]+}} [[BAR_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[Y:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[Y_NAME]] {{%[0-9]+}}

// No DebugInlinedAt exists.
// CHECK-NOT: {{%[0-9]+ = OpExtInst .* DebugInlinedAt}}

// The shader calls Foo and Bar through real function calls.
// CHECK: OpFunctionCall %uint %Foo
// CHECK: OpFunctionCall %uint %Bar

// Foo has its own scope. On entry, the line is the declaration line of Foo, and
// the DebugDeclare of `x` names the parameter.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare [[X]] %x

// Bar has its own scope. On entry, the line is the declaration line of Bar, and
// the DebugDeclare of `y` names the parameter.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[BAR]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[BAR_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare [[Y]] %y

StructuredBuffer<uint> buffer0;
RWStructuredBuffer<uint> result;

uint Foo(uint x) {
    return x * 2;
}

uint Bar(uint y) {
    return y + 100;
}

[numthreads(1,1,1)]
void computeMain(uint3 threadId : SV_DispatchThreadID)
{
    uint a = buffer0[0];
    result[0] = Foo(a);
    result[1] = Bar(a);
}
