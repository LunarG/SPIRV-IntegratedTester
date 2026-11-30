// RUN: %dxc %s -spirv -T cs_6_0 -E computeMain -Od -Zi -fspv-debug=vulkan-with-source -Fo %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: dxc

// This test asserts that two nested calls stay real calls. Each function keeps
// its own scope.
//
// computeMain calls Bar, and Bar calls Foo.
// With -Od, dxc does not inline, so Bar and Foo stay separate functions.

// In DebugFunction, the two wildcard operands after Name are Type and Source.
// Line comes next.
//
// These names and declarations can match in any order.
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[Y_NAME:%[0-9]+]] = OpString "y"
// CHECK-DAG: [[BAR_NAME:%[0-9]+]] = OpString "Bar"
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[BAR:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[BAR_NAME]] {{%[0-9]+ %[0-9]+}} [[BAR_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[Y:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[Y_NAME]] {{%[0-9]+}}

// No DebugInlinedAt exists.
// CHECK-NOT: {{%[0-9]+ = OpExtInst .* DebugInlinedAt}}

// computeMain calls Bar with a real OpFunctionCall.
// CHECK: OpFunctionCall %uint %Bar

// Each function starts with its own scope, on its declaration line. The
// DebugDeclare of each parameter names that parameter. Bar calls Foo with a
// real OpFunctionCall.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[BAR]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[BAR_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare [[Y]] %y
// CHECK: OpFunctionCall %uint %Foo
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare [[X]] %x

StructuredBuffer<uint> buffer0;
RWStructuredBuffer<uint> result;

uint Foo(uint x) {
    return x * 2;
}

uint Bar(uint y) {
    return Foo(y) + 1;
}

[numthreads(1,1,1)]
void computeMain(uint3 threadId : SV_DispatchThreadID)
{
    uint a = buffer0[0];
    result[0] = Bar(a);
}
