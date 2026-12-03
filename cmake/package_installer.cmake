# Runs at build time to extract version & git build number and invoke Inno Setup (ISCC.exe).

set(APP_VERSION "0.1.0")
if(EXISTS "${PROJECT_GODOT}")
    file(READ "${PROJECT_GODOT}" _godot_cfg)
    if(_godot_cfg MATCHES "config/version=\"([^\"]+)\"")
        set(APP_VERSION "${CMAKE_MATCH_1}")
    endif()
endif()

set(APP_BUILD "0")
if(EXISTS "${BUILD_INFO_GD}")
    file(READ "${BUILD_INFO_GD}" _build_info)
    if(_build_info MATCHES "const BUILD_NUMBER: int = ([0-9]+)")
        set(APP_BUILD "${CMAKE_MATCH_1}")
    endif()
endif()

message(STATUS "Packaging installer: Reversi ${APP_VERSION} (build ${APP_BUILD})")

file(TO_NATIVE_PATH "${SOURCE_DIR}" _native_source_dir)
file(TO_NATIVE_PATH "${ISS_FILE}" _native_iss_file)

execute_process(
    COMMAND "${ISCC_EXECUTABLE}"
        "/DAppVersion=${APP_VERSION}"
        "/DAppBuild=${APP_BUILD}"
        "/DSourceDir=${_native_source_dir}"
        "${_native_iss_file}"
    RESULT_VARIABLE _iscc_res
)

if(NOT _iscc_res EQUAL 0)
    message(FATAL_ERROR "Inno Setup (ISCC) failed with exit code ${_iscc_res}")
endif()
