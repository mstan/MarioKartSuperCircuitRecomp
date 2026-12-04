cmake_minimum_required(VERSION 3.20)
project(MarioKartSuperCircuitRecomp VERSION 0.1.19 LANGUAGES C CXX)
set(GBARECOMP_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/gbarecomp" CACHE PATH "Shared engine")
include("${GBARECOMP_ROOT}/cmake/GbaGame.cmake")
if(ANDROID)
    set(_netplay)
else()
    set(_netplay NETPLAY)
endif()
gbarecomp_add_game(MarioKartSuperCircuitRecomp ${_netplay}
    CONFIG game.toml DEBUG_PORT 19872 WINDOW_TITLE "MarioKartSuperCircuitRecomp"
    BOXART recomp/launcher/boxart.tga
    CONFIG_OVERLAYS symbols/AMKE_symbols.toml
    SYMBOLS symbols/imported_symbols.tsv DATA_SYMBOLS symbols/imported_data_symbols.tsv
    SOURCES src/main.cpp
        src/mksc_extended_view.cpp
        src/mksc_margin_objects.cpp
        src/mods/mksc_adaptive_view_plugin.cpp
        src/mods/mksc_presentation_plugins.cpp
        src/mods/mksc_internal_resolution_plugin.cpp)

# Reviewed USA cable SDK service. Other linkers retain the generated driver.
# This build selection participates in the startup simulation identity.
option(MKSC_NATIVE_LINK_PACKET "Use the native receive-packet qualification implementation" OFF)
if(MKSC_NATIVE_LINK_PACKET)
    if(NOT MSVC AND NOT APPLE AND NOT EMSCRIPTEN)
        target_sources(MarioKartSuperCircuitRecomp PRIVATE src/native_link_packet.cpp)
        target_link_options(MarioKartSuperCircuitRecomp PRIVATE
            -Wl,--wrap=gf_tfunc_0802DE60)
        set_property(TARGET MarioKartSuperCircuitRecomp APPEND PROPERTY
            GBARECOMP_NATIVE_SERVICES mksc-native-receive-packet-v1)
    else()
        message(STATUS "Native receive-packet binding unavailable; retaining portable generated driver")
    endif()
endif()

include(CTest)
if(BUILD_TESTING AND NOT ANDROID)
    enable_testing()
    add_executable(mksc_extended_view_tests
        tests/extended_view_tests.cpp
        "${GBARECOMP_ROOT}/tools/bios_smoke/dispatch_stub.cpp"
        src/mksc_extended_view.cpp src/mksc_margin_objects.cpp)
    target_include_directories(mksc_extended_view_tests PRIVATE
        src "${GBARECOMP_ROOT}/src/runtime")
    target_link_gbarecomp_runtime_stack(mksc_extended_view_tests)
    add_test(NAME mksc_extended_view COMMAND mksc_extended_view_tests)

    add_executable(mksc_margin_objects_tests tests/margin_objects_tests.cpp
        "${GBARECOMP_ROOT}/tools/bios_smoke/dispatch_stub.cpp" src/mksc_margin_objects.cpp)
    target_include_directories(mksc_margin_objects_tests PRIVATE src "${GBARECOMP_ROOT}/src/runtime")
    target_link_gbarecomp_runtime_stack(mksc_margin_objects_tests)
    add_test(NAME mksc_margin_objects COMMAND mksc_margin_objects_tests)

    add_executable(mksc_presentation_plugin_tests tests/presentation_plugin_tests.cpp
        "${GBARECOMP_ROOT}/tools/bios_smoke/dispatch_stub.cpp")
    target_include_directories(mksc_presentation_plugin_tests PRIVATE
        "${GBARECOMP_ROOT}/src/runtime")
    target_link_gbarecomp_runtime_stack(mksc_presentation_plugin_tests)
    add_test(NAME mksc_presentation_plugins COMMAND mksc_presentation_plugin_tests)

endif()

if(BUILD_TESTING AND NOT ANDROID)
    enable_testing()
    add_executable(mksc_flash_dispatch_test EXCLUDE_FROM_ALL tests/flash_dispatch_test.cpp)
    target_include_directories(mksc_flash_dispatch_test PRIVATE "${GBARECOMP_ROOT}/src/armv4t")
    add_test(NAME mksc_flash_dispatch_test COMMAND mksc_flash_dispatch_test)
endif()

if(GBARECOMP_NETPLAY AND NOT ANDROID)
    gbarecomp_target_netplay_view_probe(MarioKartSuperCircuitRecomp tests/netplay_view_probe.cpp)
endif()
