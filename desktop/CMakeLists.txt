cmake_minimum_required(VERSION 3.21)
project(edgedeck-desktop VERSION 0.9.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Gui Quick Qml QuickControls2 Widgets)
find_package(PkgConfig QUIET)
if(PkgConfig_FOUND)
    pkg_check_modules(PIPEWIRE IMPORTED_TARGET libpipewire-0.3)
endif()

add_executable(edgedeck-desktop
    main.cpp
    QuickshellNative.h
    QuickshellNative.cpp
    PipewirePeakMonitor.h
    PipewirePeakMonitor.cpp
    NativeSystemTray.h
    NativeSystemTray.cpp
)

target_link_libraries(edgedeck-desktop PRIVATE
    Qt6::Gui
    Qt6::Quick
    Qt6::Qml
    Qt6::QuickControls2
    Qt6::Widgets
)

if(PIPEWIRE_FOUND)
    target_compile_definitions(edgedeck-desktop PRIVATE EDGEDECK_HAS_PIPEWIRE=1)
    target_link_libraries(edgedeck-desktop PRIVATE PkgConfig::PIPEWIRE)
    message(STATUS "EdgeDeck Desktop: libpipewire-0.3 enabled (real-time VU meters)")
else()
    message(STATUS "EdgeDeck Desktop: libpipewire-0.3 not found (VU meters disabled)")
endif()
