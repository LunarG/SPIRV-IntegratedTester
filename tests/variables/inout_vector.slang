// RUN: %slangc %s -target spirv -g -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: slangc
// XFAIL: *
// The known defect is SPIRV-Tools#6718. After spirv-opt, a DebugValue names an OpUndef.

// glslang with spirv-opt emits no OpUndef for this same shader shape, so the
// assertions below describe an achievable result and not a guess.

// A DebugLocalVariable instruction must describe `v` in main, and another must
// describe the parameter `v` of addOne.
// CHECK: %v = OpExtInst {{.*}} DebugLocalVariable
// CHECK: %v_0 = OpExtInst {{.*}} DebugLocalVariable

// After main loads `v`, the Value operand of DebugValue for `v` is the value
// that main loaded.
// CHECK: [[LOAD:%[0-9]+]] = OpLoad %v4float
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue %v [[LOAD]]

// main calls addOne with the value of `v`. The Value operand of DebugValue for
// the parameter of addOne (also named `v`) must be the value that main loaded.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue %v_0 [[LOAD]]

// A real OpFAdd instruction adds one to the parameter of addOne. The Value
// operand of DebugValue for the parameter must be this sum.
// CHECK: [[SUM:%[0-9]+]] = OpFAdd %v4float
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue %v_0 [[SUM]]

// After addOne returns, the Value operand of DebugValue for `v` in main must be
// the sum above. The inout parameter writes that value back to `v`.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugValue %v [[SUM]]

struct SSBO {
    float4 data;
};

[[vk::binding(1, 0)]]
RWStructuredBuffer<SSBO> ssbo;

void addOne(inout float4 v) {
    v = v + float4(1.0, 1.0, 1.0, 1.0);
}

[shader("compute")]
[numthreads(1, 1, 1)]
void main() {
    float4 v = ssbo[0].data;
    addOne(v);
    ssbo[0].data = v;
}
