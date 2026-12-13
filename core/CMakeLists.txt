# ---- NeuralAmpModelerCore, built from its sources ----
file(GLOB NAM_SOURCES CONFIGURE_DEPENDS
  "${nam_SOURCE_DIR}/NAM/*.cpp"
  "${nam_SOURCE_DIR}/NAM/*/*.cpp")
add_library(amplab_nam STATIC ${NAM_SOURCES})
target_include_directories(amplab_nam SYSTEM PUBLIC
  "${nam_SOURCE_DIR}"
  "${nam_SOURCE_DIR}/Dependencies/nlohmann"
  "${eigen_SOURCE_DIR}")
target_compile_definitions(amplab_nam PUBLIC NAM_SAMPLE_FLOAT NAM_ENABLE_A2_FAST)
target_compile_features(amplab_nam PUBLIC cxx_std_20)
if(MSVC)
  target_compile_options(amplab_nam PRIVATE /W0)
else()
  target_compile_options(amplab_nam PRIVATE -w)
endif()

# ---- FFTConvolver ----
add_library(amplab_fftconvolver STATIC
  "${fftconvolver_SOURCE_DIR}/AudioFFT.cpp"
  "${fftconvolver_SOURCE_DIR}/FFTConvolver.cpp"
  "${fftconvolver_SOURCE_DIR}/TwoStageFFTConvolver.cpp"
  "${fftconvolver_SOURCE_DIR}/Utilities.cpp")
target_include_directories(amplab_fftconvolver SYSTEM PUBLIC "${fftconvolver_SOURCE_DIR}")
if(MSVC)
  target_compile_options(amplab_fftconvolver PRIVATE /W0)
else()
  target_compile_options(amplab_fftconvolver PRIVATE -w)
endif()

# ---- AmpLab core (no JUCE) ----
add_library(amplab_core STATIC
  src/AmpDefinition.cpp
  src/AmpRig.cpp
  src/AudioFile.cpp
  src/Convolution.cpp
  src/Engine.cpp
  src/Loudness.cpp
  src/Resampler.cpp
  src/Tonestack.cpp
  src/Realtime.cpp)
target_include_directories(amplab_core PUBLIC include PRIVATE src "${drlibs_SOURCE_DIR}")
target_link_libraries(amplab_core PUBLIC amplab_nam PRIVATE amplab_fftconvolver)
target_compile_features(amplab_core PUBLIC cxx_std_20)
if(NOT MSVC)
  target_compile_options(amplab_core PRIVATE -Wall -Wextra -Wpedantic)
endif()
