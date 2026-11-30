// RUN: %slangc %s -target spirv -g -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc

// This test asserts that the debug information describes a loop that the shader
// asks to keep, with [loop], and a call of Foo inside it.
//
// The loop stays a loop. Slang inlines Foo inside the loop body.

// These names and declarations can match in any order.
// CHECK-DAG: [[FOO_NAME:%[0-9]+]] = OpString "Foo"
// CHECK-DAG: [[X_NAME:%[0-9]+]] = OpString "x"
// CHECK-DAG: [[I_NAME:%[0-9]+]] = OpString "i"
// CHECK-DAG: [[FOO:%[0-9]+]] = OpExtInst {{.*}} DebugFunction [[FOO_NAME]] {{%[0-9]+ %[0-9]+}} [[FOO_LINE:%uint_[0-9]+]]
// CHECK-DAG: [[X:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[X_NAME]] {{%[0-9]+}}
// CHECK-DAG: [[I:%[a-zA-Z_0-9]+]] = OpExtInst {{.*}} DebugLocalVariable [[I_NAME]] {{%[0-9]+}}

// This test captures the line and the scope of the DebugInlinedAt of the call.
// CHECK: [[CALL:%[0-9]+]] = OpExtInst {{.*}} DebugInlinedAt [[CALL_LINE:%uint_[0-9]+]] [[CALL_SCOPE:%[0-9]+]]

// Before the loop, `i` holds its initial value.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[I]] %uint_0

// The loop is still a loop. The DontUnroll loop control carries the request of
// the shader.
// CHECK: OpLoopMerge {{%[0-9]+}} {{%[0-9]+}} DontUnroll

// In the loop body, the line is the line of the call. The inlined copy then
// starts with a DebugScope that names Foo and the DebugInlinedAt. On entry, the
// line is the declaration line of Foo. The parameter `x` holds the value that
// Foo multiplies. Inside the copy, the line leaves the line of the call.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[FOO]] [[CALL]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[FOO_LINE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[X]] [[X_VAL:%[0-9]+]]
// CHECK-NOT: DebugLine {{%[0-9]+}} [[CALL_LINE]]
// CHECK: {{%[0-9]+}} = OpIMul %uint [[X_VAL]] %uint_2

// Right after the copy, the scope returns to the scope of the call, on the line
// of the call.
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugScope [[CALL_SCOPE]]
// CHECK-NEXT: {{%[0-9]+}} = OpExtInst {{.*}} DebugLine {{%[0-9]+}} [[CALL_LINE]]

// At the end of the body, the shader increments `i`. The DebugValue of `i`
// names the incremented value.
// CHECK: [[NEXT:%[a-zA-Z_0-9]+]] = OpIAdd %uint {{%[a-zA-Z_0-9]+}}
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue [[I]] [[NEXT]]

StructuredBuffer<uint> buffer0;
RWStructuredBuffer<uint> result;

uint Foo(uint x) {
    return x * 2;
}

[shader("compute")]
[numthreads(1,1,1)]
void computeMain(uint3 threadId : SV_DispatchThreadID)
{
    [loop]
    for (uint i = 0; i < 2; i++) {
        result[i] = Foo(buffer0[i]);
    }
}
