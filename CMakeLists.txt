cmake_minimum_required(VERSION 3.24)

project(AmpLab VERSION 0.1.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

option(AMPLAB_BUILD_TESTS   "Build the unit tests"            ON)
option(AMPLAB_BUILD_AMPCLI  "Build the ampcli tool"           ON)
option(AMPLAB_BUILD_DESKTOP "Build the JUCE desktop app"      OFF)
set(AMPLAB_ASIO_SDK_DIR "" CACHE PATH "Path to the Steinberg ASIO SDK (desktop app, Windows only; empty = WASAPI only)")

if(MSVC)
  add_compile_options(/W4 /permissive- /utf-8 /bigobj)
  add_compile_definitions(NOMINMAX WIN32_LEAN_AND_MEAN _USE_MATH_DEFINES)
endif()

include(cmake/Dependencies.cmake)

add_subdirectory(core)

if(AMPLAB_BUILD_AMPCLI)
  add_subdirectory(tools/ampcli)
endif()

if(AMPLAB_BUILD_TESTS)
  enable_testing()
  add_subdirectory(tests)
endif()

if(AMPLAB_BUILD_DESKTOP)
  add_subdirectory(apps/desktop)
endif()
