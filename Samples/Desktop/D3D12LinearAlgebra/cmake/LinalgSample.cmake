include_guard(GLOBAL)

set(AGILITY_SDK_PATH "" CACHE PATH
  "Local Agility SDK root containing include and <architecture>/sdkbin")
set(DXC_VERSION "1.10.2611.19" CACHE STRING
  "Microsoft.Direct3D.DXC package version")
set(AGILITY_SDK_VERSION "1.621" CACHE STRING
  "Microsoft.Direct3D.D3D12 package version")
set(WARP_VERSION "1.0.23" CACHE STRING
  "Microsoft.Direct3D.WARP package version")

set(NUGET_PACKAGES_DIR "${CMAKE_BINARY_DIR}/packages" CACHE PATH
    "NuGet package installation directory")

if(NOT AGILITY_SDK_PATH)
  find_program(NUGET_EXE nuget.exe HINTS "${CMAKE_BINARY_DIR}/nuget")
  if(NOT NUGET_EXE)
    message(STATUS "Downloading nuget.exe")
    file(MAKE_DIRECTORY "${CMAKE_BINARY_DIR}/nuget")
    file(DOWNLOAD
      "https://dist.nuget.org/win-x86-commandline/latest/nuget.exe"
      "${CMAKE_BINARY_DIR}/nuget/nuget.exe"
      TLS_VERIFY ON)
    find_program(NUGET_EXE nuget.exe REQUIRED
      HINTS "${CMAKE_BINARY_DIR}/nuget")
  endif()
endif()

function(install_nuget_package package version marker)
  set(package_root "${NUGET_PACKAGES_DIR}/${package}.${version}")
  if(NOT EXISTS "${package_root}/${marker}")
    message(STATUS "Installing ${package} ${version}")
    execute_process(
      COMMAND "${NUGET_EXE}" install -ForceEnglishOutput -NonInteractive
              "${package}" -Version "${version}"
              -OutputDirectory "${NUGET_PACKAGES_DIR}"
      RESULT_VARIABLE result
      OUTPUT_VARIABLE nuget_output
      ERROR_VARIABLE nuget_output)
    if(NOT result EQUAL 0)
      message(FATAL_ERROR
        "nuget install ${package} ${version} failed with exit code ${result}:\n${nuget_output}")
    endif()
    if(NOT EXISTS "${package_root}/${marker}")
      message(FATAL_ERROR
        "nuget installed ${package} ${version}, but ${marker} was not found")
    endif()
  endif()
endfunction()

if(NOT AGILITY_SDK_PATH)
  install_nuget_package(Microsoft.Direct3D.DXC "${DXC_VERSION}"
    "build/native/Microsoft.Direct3D.DXC.targets")
  install_nuget_package(Microsoft.Direct3D.D3D12 "${AGILITY_SDK_VERSION}"
    "build/native/Microsoft.Direct3D.D3D12.targets")
  install_nuget_package(Microsoft.Direct3D.WARP "${WARP_VERSION}"
    "build/native/Microsoft.Direct3D.WARP.targets")
endif()

function(linalg_add_sample target source)
    if(CMAKE_GENERATOR_PLATFORM MATCHES "^[Aa][Rr][Mm]64$" OR
      CMAKE_SYSTEM_PROCESSOR MATCHES "^(ARM64|arm64|aarch64)$")
    set(platform arm64)
  elseif(CMAKE_SIZEOF_VOID_P EQUAL 8)
    set(platform x64)
  else()
    message(FATAL_ERROR "The preview DXC package supports only ARM64 and x64")
  endif()

  if(AGILITY_SDK_PATH)
    get_filename_component(sdk_root "${AGILITY_SDK_PATH}" ABSOLUTE
      BASE_DIR "${CMAKE_SOURCE_DIR}")
    set(agility_sdk_include "${sdk_root}/include")
    set(agility_sdk_bin "${sdk_root}/${platform}/sdkbin")
    set(dxc_bin "${agility_sdk_bin}")
    set(d3d12_library "${sdk_root}/${platform}/HLK/d3d12.lib")
    set(warp_dll "${sdk_root}/${platform}/HLK/d3d10warp.dll")
    set(shader_include_args)
  else()
    set(dxc_native_root
      "${NUGET_PACKAGES_DIR}/Microsoft.Direct3D.DXC.${DXC_VERSION}/build/native")
    set(agility_sdk_root
      "${NUGET_PACKAGES_DIR}/Microsoft.Direct3D.D3D12.${AGILITY_SDK_VERSION}")
    set(warp_root
      "${NUGET_PACKAGES_DIR}/Microsoft.Direct3D.WARP.${WARP_VERSION}")
    set(agility_sdk_include "${agility_sdk_root}/build/native/include")
    set(agility_sdk_bin "${agility_sdk_root}/build/native/bin/${platform}")
    set(dxc_bin "${dxc_native_root}/bin/${platform}")
    set(d3d12_library d3d12)
    set(warp_dll "${warp_root}/build/native/bin/${platform}/d3d10warp.dll")
    set(shader_include_args -I "${dxc_native_root}/include/hlsl")
  endif()

  foreach(required_file IN ITEMS
      "${agility_sdk_include}/d3d12.h"
      "${agility_sdk_bin}/D3D12Core.dll"
      "${agility_sdk_bin}/D3D12SDKLayers.dll"
      "${dxc_bin}/dxc.exe" "${dxc_bin}/dxcompiler.dll"
      "${dxc_bin}/dxil.dll" "${warp_dll}")
    if(NOT EXISTS "${required_file}")
      message(FATAL_ERROR "Required SDK file not found: ${required_file}")
    endif()
  endforeach()
  if(AGILITY_SDK_PATH AND NOT EXISTS "${d3d12_library}")
    message(FATAL_ERROR "Required SDK file not found: ${d3d12_library}")
  endif()

  set(sample_output_dir "${CMAKE_CURRENT_BINARY_DIR}")
  if(CMAKE_CONFIGURATION_TYPES)
    string(APPEND sample_output_dir "/$<CONFIG>")
  endif()
  add_executable(${target} "${source}")
  set_target_properties(${target} PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${sample_output_dir}")
  target_compile_features(${target} PRIVATE cxx_std_20)
  target_include_directories(${target} BEFORE PRIVATE
    "${agility_sdk_include}")
  target_link_libraries(${target} PRIVATE ${d3d12_library} dxgi dxguid)

  add_custom_command(TARGET ${target} POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E make_directory
      "$<TARGET_FILE_DIR:${target}>/D3D12"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
      "${agility_sdk_bin}/D3D12Core.dll"
      "$<TARGET_FILE_DIR:${target}>/D3D12"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
      "${agility_sdk_bin}/D3D12SDKLayers.dll"
      "$<TARGET_FILE_DIR:${target}>/D3D12"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
      "${warp_dll}" "$<TARGET_FILE_DIR:${target}>/D3D12"
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
      "${warp_dll}" "$<TARGET_FILE_DIR:${target}>"
    VERBATIM)

  set(shader_outputs)
  foreach(shader IN LISTS ARGN)
    get_filename_component(shader_name "${shader}" NAME_WE)
    set(shader_output "${sample_output_dir}/${shader_name}.cso")
    add_custom_command(OUTPUT "${shader_output}"
      COMMAND ${CMAKE_COMMAND} -E make_directory
        "${sample_output_dir}"
      COMMAND "${dxc_bin}/dxc.exe" -E main -T cs_6_10 -enable-16bit-types
        ${shader_include_args} "${CMAKE_CURRENT_SOURCE_DIR}/${shader}"
        -Fo "${shader_output}"
      DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/${shader}"
        "${dxc_bin}/dxc.exe" "${dxc_bin}/dxcompiler.dll" "${dxc_bin}/dxil.dll"
      VERBATIM)
    list(APPEND shader_outputs "${shader_output}")
  endforeach()
  add_custom_target(${target}-shaders DEPENDS ${shader_outputs})
  add_dependencies(${target} ${target}-shaders)
endfunction()
