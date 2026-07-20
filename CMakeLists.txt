cmake_minimum_required(VERSION 3.16)

project(fourIDEas VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_library(fourideas_core
    src/core/AppPaths.cpp
    src/core/Diagnostics.cpp
    src/core/FileService.cpp
    src/core/GitService.cpp
    src/core/PackageManager.cpp
    src/core/Process.cpp
    src/core/ProjectModel.cpp
    src/core/PythonEnvironment.cpp
    src/core/SearchService.cpp
    src/core/Settings.cpp
    src/core/Toolchain.cpp
)

target_include_directories(fourideas_core
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/src
)

if(MSVC)
    target_compile_options(fourideas_core PRIVATE /W4)
else()
    target_compile_options(fourideas_core PRIVATE -Wall -Wextra -Wpedantic)
endif()

add_library(fourideas_app
    src/app/CommandRegistry.cpp
)

target_include_directories(fourideas_app
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/src
)

target_link_libraries(fourideas_app PUBLIC fourideas_core)

add_library(fourideas_editor
    src/editor/SyntaxHighlighter.cpp
)

target_include_directories(fourideas_editor
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/src
)

add_library(fourideas_run
    src/run/RunConfiguration.cpp
)

target_include_directories(fourideas_run
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/src
)

target_link_libraries(fourideas_run PUBLIC fourideas_core)

add_library(fourideas_terminal
    src/terminal/TerminalSession.cpp
)

target_include_directories(fourideas_terminal
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/src
)

add_library(fourideas_ui
    src/ui/DesignSystem.cpp
)

target_include_directories(fourideas_ui
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/src
)

add_library(fourideas_native)

target_include_directories(fourideas_native
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/include
)

target_link_libraries(fourideas_native
    PUBLIC
        fourideas_app
        fourideas_core
        fourideas_editor
        fourideas_run
        fourideas_terminal
        fourideas_ui
)

if(APPLE)
    enable_language(OBJCXX)
    target_sources(fourideas_native PRIVATE src/native/macos/NativeAppMac.mm)
    target_link_libraries(fourideas_native PUBLIC "-framework Cocoa")
    target_compile_options(fourideas_native PRIVATE -fobjc-arc)
elseif(WIN32)
    target_sources(fourideas_native PRIVATE src/native/windows/NativeAppWin32.cpp)
    target_link_libraries(fourideas_native PUBLIC user32 gdi32 shell32)
else()
    find_package(X11 REQUIRED)
    target_sources(fourideas_native PRIVATE src/native/linux/NativeAppX11.cpp)
    target_include_directories(fourideas_native PRIVATE ${X11_INCLUDE_DIR})
    target_link_libraries(fourideas_native PUBLIC ${X11_LIBRARIES})
endif()

add_executable(fourideas
    src/main.cpp
)

target_link_libraries(fourideas PRIVATE fourideas_native)

enable_testing()

add_executable(fourideas_basic_tests
    tests/basic_tests.cpp
)

target_link_libraries(fourideas_basic_tests
    PRIVATE
        fourideas_app
        fourideas_core
        fourideas_ui
)

add_test(NAME fourideas_basic_tests COMMAND fourideas_basic_tests)

if(APPLE)
    set_target_properties(fourideas PROPERTIES
        MACOSX_BUNDLE TRUE
        MACOSX_BUNDLE_GUI_IDENTIFIER studio.thedj.fourideas
        MACOSX_BUNDLE_BUNDLE_NAME "fourIDEas"
        MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION}
        MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    )
endif()
