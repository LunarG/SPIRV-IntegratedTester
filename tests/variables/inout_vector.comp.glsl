// RUN: %glslang %s -V --quiet -gVS -o %t.spv
// RUN: %spirv_dis %t.spv | %check %s
// REQUIRES: glslang

// A DebugDeclare instruction describes `v` in main. This instruction binds
// `v` to real memory.
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare {{%[0-9]+}} %v_0

// After addOne returns, the value that addOne computed must reach the memory
// that DebugDeclare binds to `v`.
// CHECK: {{%[0-9]+}} = OpFunctionCall %void {{.*}}
// CHECK: [[BACK:%[0-9]+]] = OpLoad %v4float
// CHECK: OpStore %v_0 [[BACK]]

// A DebugDeclare instruction must also describe the parameter `v` of addOne,
// and bind it to real memory.
// CHECK: %v = OpFunctionParameter {{.*}}
// CHECK-NEXT: {{%[0-9]+}} = OpLabel
// CHECK: {{%[0-9]+}} = OpExtInst {{.*}} DebugDeclare {{%[0-9]+}} %v {{%[0-9]+}}

// Inside addOne, a real OpFAdd instruction adds one to `v`. This sum must
// reach the memory that DebugDeclare binds to `v`.
// CHECK: [[SUM:%[0-9]+]] = OpFAdd %v4float
// CHECK: OpStore %v [[SUM]]

#version 450
layout(set = 0, binding = 1, std430) buffer SSBO {
    vec4 data;
};

void addOne(inout vec4 v) {
    v = v + vec4(1.0, 1.0, 1.0, 1.0);
}

void main() {
    vec4 v = data;
    addOne(v);
    data = v;
}
