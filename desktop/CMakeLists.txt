cmake_minimum_required(VERSION 3.21)
project(edgedeck-desktop VERSION 0.9.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Gui Quick Qml QuickControls2)

qt_add_executable(edgedeck-desktop
    main.cpp
    QuickshellNative.h
    QuickshellNative.cpp
)

target_link_libraries(edgedeck-desktop PRIVATE
    Qt6::Gui
    Qt6::Quick
    Qt6::Qml
    Qt6::QuickControls2
)
