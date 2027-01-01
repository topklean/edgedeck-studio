cmake_minimum_required(VERSION 3.21)
project(edgedeck-desktop VERSION 0.9.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Gui Quick Qml QuickControls2 Widgets)
find_package(Qt6 QUIET COMPONENTS Svg)
find_package(PkgConfig QUIET)
if(PkgConfig_FOUND)
    pkg_check_modules(PIPEWIRE IMPORTED_TARGET libpipewire-0.3)
    pkg_check_modules(SQLITE3 IMPORTED_TARGET sqlite3)
    option(EDGEDECK_PREFER_LIBUSB "Prefer hidapi-libusb over hidapi-hidraw on Linux" OFF)
    if(EDGEDECK_PREFER_LIBUSB)
        pkg_check_modules(HIDAPI IMPORTED_TARGET hidapi-libusb)
        if(HIDAPI_FOUND)
            set(EDGEDECK_HIDAPI_BACKEND "hidapi-libusb")
        else()
            pkg_check_modules(HIDAPI IMPORTED_TARGET hidapi-hidraw)
            if(HIDAPI_FOUND)
                set(EDGEDECK_HIDAPI_BACKEND "hidapi-hidraw")
            endif()
        endif()
    else()
        pkg_check_modules(HIDAPI IMPORTED_TARGET hidapi-hidraw)
        if(HIDAPI_FOUND)
            set(EDGEDECK_HIDAPI_BACKEND "hidapi-hidraw")
        else()
            pkg_check_modules(HIDAPI IMPORTED_TARGET hidapi-libusb)
            if(HIDAPI_FOUND)
                set(EDGEDECK_HIDAPI_BACKEND "hidapi-libusb")
            endif()
        endif()
    endif()
endif()

add_executable(edgedeck-desktop
    main.cpp
    QuickshellNative.h
    QuickshellNative.cpp
    PipewirePeakMonitor.h
    PipewirePeakMonitor.cpp
    NativeSystemTray.h
    NativeSystemTray.cpp
    NativeStreamDeckHid.h
    NativeStreamDeckHid.cpp
    NativeMusicLibrary.h
    NativeMusicLibrary.cpp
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

if(Qt6Svg_FOUND)
    target_compile_definitions(edgedeck-desktop PRIVATE EDGEDECK_HAS_QTSVG=1)
    target_link_libraries(edgedeck-desktop PRIVATE Qt6::Svg)
    message(STATUS "EdgeDeck Desktop: Qt6::Svg enabled (native Stream Deck SVG->JPEG renderer)")
endif()

if(HIDAPI_FOUND)
    target_compile_definitions(edgedeck-desktop PRIVATE EDGEDECK_HAS_HIDAPI=1)
    target_link_libraries(edgedeck-desktop PRIVATE PkgConfig::HIDAPI)
    message(STATUS "EdgeDeck Desktop: ${EDGEDECK_HIDAPI_BACKEND} enabled (native Stream Deck HID)")
else()
    message(STATUS "EdgeDeck Desktop: hidapi not found (native Stream Deck HID disabled)")
endif()

if(SQLITE3_FOUND)
    target_compile_definitions(edgedeck-desktop PRIVATE EDGEDECK_HAS_SQLITE3=1)
    target_link_libraries(edgedeck-desktop PRIVATE PkgConfig::SQLITE3)
    message(STATUS "EdgeDeck Desktop: sqlite3 enabled (native zero-Python music library)")
else()
    message(STATUS "EdgeDeck Desktop: sqlite3 not found (music library will fall back to Python)")
endif()
