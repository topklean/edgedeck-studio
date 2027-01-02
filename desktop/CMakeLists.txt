cmake_minimum_required(VERSION 3.21)
project(edgedeck-desktop VERSION 0.9.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Gui Quick Qml QuickControls2 Widgets)
find_package(Qt6 QUIET COMPONENTS Svg WaylandClient WaylandClientPrivate GuiPrivate)
find_package(PkgConfig QUIET)
find_program(WAYLAND_SCANNER_EXECUTABLE NAMES wayland-scanner)
if(PkgConfig_FOUND)
    pkg_check_modules(PIPEWIRE IMPORTED_TARGET libpipewire-0.3)
    pkg_check_modules(SQLITE3 IMPORTED_TARGET sqlite3)
    pkg_check_modules(WAYLAND_CLIENT IMPORTED_TARGET wayland-client)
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

set(EDGEDECK_LAYER_SHELL_SOURCES
    NativeLayerShell.h
    NativeLayerShell.cpp
)
set(EDGEDECK_USE_WLR_LAYER_SHELL OFF)
if(Qt6WaylandClient_FOUND AND Qt6WaylandClientPrivate_FOUND AND WAYLAND_CLIENT_FOUND AND WAYLAND_SCANNER_EXECUTABLE)
    set(WLR_LAYER_XML "${CMAKE_CURRENT_SOURCE_DIR}/protocols/wlr-layer-shell-unstable-v1.xml")
    set(WLR_LAYER_HDR "${CMAKE_CURRENT_BINARY_DIR}/wlr-layer-shell-unstable-v1-client-protocol.h")
    set(WLR_LAYER_SRC "${CMAKE_CURRENT_BINARY_DIR}/wlr-layer-shell-unstable-v1-client-protocol.c")
    add_custom_command(
        OUTPUT "${WLR_LAYER_HDR}"
        COMMAND "${WAYLAND_SCANNER_EXECUTABLE}" client-header "${WLR_LAYER_XML}" "${WLR_LAYER_HDR}"
        DEPENDS "${WLR_LAYER_XML}"
        COMMENT "Generating wlr-layer-shell-unstable-v1 client header"
    )
    add_custom_command(
        OUTPUT "${WLR_LAYER_SRC}"
        COMMAND "${WAYLAND_SCANNER_EXECUTABLE}" private-code "${WLR_LAYER_XML}" "${WLR_LAYER_SRC}"
        DEPENDS "${WLR_LAYER_XML}"
        COMMENT "Generating wlr-layer-shell-unstable-v1 client protocol code"
    )
    list(APPEND EDGEDECK_LAYER_SHELL_SOURCES "${WLR_LAYER_HDR}" "${WLR_LAYER_SRC}")
    set(EDGEDECK_USE_WLR_LAYER_SHELL ON)
endif()

add_executable(edgedeck-desktop
    main.cpp
    QuickshellNative.h
    QuickshellNative.cpp
    ${EDGEDECK_LAYER_SHELL_SOURCES}
    PipewirePeakMonitor.h
    PipewirePeakMonitor.cpp
    NativeSystemTray.h
    NativeSystemTray.cpp
    NativeStreamDeckHid.h
    NativeStreamDeckHid.cpp
    NativeMusicLibrary.h
    NativeMusicLibrary.cpp
    NativeLyricsKaraoke.h
    NativeLyricsKaraoke.cpp
)

target_include_directories(edgedeck-desktop PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")

target_link_libraries(edgedeck-desktop PRIVATE
    Qt6::Gui
    Qt6::Quick
    Qt6::Qml
    Qt6::QuickControls2
    Qt6::Widgets
)

if(EDGEDECK_USE_WLR_LAYER_SHELL)
    target_compile_definitions(edgedeck-desktop PRIVATE EDGEDECK_HAS_WLR_LAYER_SHELL=1)
    target_link_libraries(edgedeck-desktop PRIVATE Qt6::WaylandClient Qt6::WaylandClientPrivate Qt6::GuiPrivate PkgConfig::WAYLAND_CLIENT)
    message(STATUS "EdgeDeck Desktop: native Wayland wlr-layer-shell enabled (exclusive Deck surface)")
else()
    message(STATUS "EdgeDeck Desktop: wlr-layer-shell unavailable (falling back to standard fullscreen)")
endif()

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
