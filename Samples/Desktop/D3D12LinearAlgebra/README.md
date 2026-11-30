# HLSL Linear Algebra Examples

This repository contains standalone HLSL matrix multiplication shaders and
native D3D12 linear algebra samples.

## Build With a Local Agility SDK

Set `AGILITY_SDK_PATH` to an extracted SDK to use its headers, DXC, D3D12 import
library and runtime, and WARP without downloading or invoking NuGet:

```powershell
cmake -S . -B build/local -G Ninja `
  '-DCMAKE_BUILD_TYPE=Release' `
  "-DAGILITY_SDK_PATH=$PWD/D3D12_AgilitySDK_preview_2026_11_23/1.621"
cmake --build build/local
./build/local/sin-network/sin-network.exe
./build/local/xor-network/xor-network.exe
```

The SDK root must contain `include`, `<architecture>/sdkbin` with `dxc.exe`,
`dxcompiler.dll`, `dxil.dll`, `D3D12Core.dll`, and `D3D12SDKLayers.dll`, and
`<architecture>/HLK` with `d3d12.lib` and `d3d10warp.dll`. Supported architectures
are x64 and ARM64. Missing files produce a configure error, not a NuGet fallback.
Relative SDK paths are resolved against the CMake source directory.

CMake compiles each HLSL shader to a `.cso` file beside its executable. The hosts
load these files and do not link DXC or require compiler DLLs at run time. The
bundled compiler supplies `dx/linalg.h`. Shader source changes are rebuilt by
`cmake --build`. Optional executable arguments select compiled `.cso` files,
not HLSL source files. Capability queries always run before pipeline creation.
Execution requires experimental shader model support on the system.

Without `AGILITY_SDK_PATH`, CMake installs DXC, Agility SDK, and WARP through
NuGet using `DXC_VERSION`, `AGILITY_SDK_VERSION`, and `WARP_VERSION`. Clear the
path with `-DAGILITY_SDK_PATH=` to return to NuGet dependencies.

## Implementation Examples

This repository demonstrates different approaches based on feature availability:

- **[Standalone shaders](standalone-shaders/README.md)**: three GEMM
  implementations using groupshared memory, wave-scope matrix operations, and
  threadgroup-scope matrix operations.
- **[sin-network](sin-network/README.md)**: a complete native D3D12 sample that
  approximates `sin(x)` with a 16-neuron network and thread-scope matrix-vector
  multiplication. Its README contains build instructions and a walkthrough of
  the C++ host, HLSL shader, resource layout, and dispatch flow.
- **[xor-network](xor-network/README.md)**: a complete native D3D12 sample that
  classifies the four XOR inputs as one batch with a `2 -> 4 -> 1` network,
  compares FP16 threadgroup matrix multiplication with a wave-tiled GEMM
  implementation, and verifies both output matrices agree.
