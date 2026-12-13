# Third-party dependencies, all pinned to an exact tag or commit.
# Update a version only on purpose, and record it in CLAUDE.md.
include(FetchContent)
set(FETCHCONTENT_QUIET ON)

# NeuralAmpModelerCore (MIT) v0.6.2 = c52bc01c510fefeb466b674a6f4441719f690177
# Its own CMakeLists builds tools we do not need, so we only fetch the sources
# (SOURCE_SUBDIR points at a folder without CMakeLists.txt) and build them in core/.
# nlohmann/json (MIT) comes vendored inside this repository.
FetchContent_Declare(nam
  GIT_REPOSITORY https://github.com/sdatkinson/NeuralAmpModelerCore.git
  GIT_TAG        v0.6.2
  GIT_SHALLOW    TRUE
  GIT_SUBMODULES ""
  SOURCE_SUBDIR  _amplab_sources_only)

# Eigen (MPL-2.0), the commit NeuralAmpModelerCore v0.6.2 pins as its submodule.
FetchContent_Declare(eigen
  URL      https://gitlab.com/libeigen/eigen/-/archive/bc3b39870ecb690a623a3f49149a358b95c5781d/eigen-bc3b39870ecb690a623a3f49149a358b95c5781d.tar.gz
  URL_HASH SHA256=5f6557d1aca6e959a4b955c55f2935261fd30de59c0c79e35bc6d5cbe1de22d1
  DOWNLOAD_EXTRACT_TIMESTAMP TRUE
  SOURCE_SUBDIR  _amplab_sources_only)

# FFTConvolver (MIT), master at f2cdeb04c42141d2caec19ca4f137398b2a76b85
FetchContent_Declare(fftconvolver
  GIT_REPOSITORY https://github.com/HiFi-LoFi/FFTConvolver.git
  GIT_TAG        f2cdeb04c42141d2caec19ca4f137398b2a76b85
  SOURCE_SUBDIR  _amplab_sources_only)

# dr_wav from dr_libs (public domain or MIT-0), tag wav-0.14.6 = 35b5c392cc15456736c440a68dbe073178bbffe0
FetchContent_Declare(drlibs
  GIT_REPOSITORY https://github.com/mackron/dr_libs.git
  GIT_TAG        wav-0.14.6
  GIT_SHALLOW    TRUE
  SOURCE_SUBDIR  _amplab_sources_only)

FetchContent_MakeAvailable(nam eigen fftconvolver drlibs)

if(AMPLAB_BUILD_TESTS)
  # Catch2 (BSL-1.0) v3.16.1 = 5010924c4d8e912e64fd64a11819eecacf572c06
  FetchContent_Declare(Catch2
    GIT_REPOSITORY https://github.com/catchorg/Catch2.git
    GIT_TAG        v3.16.1
    GIT_SHALLOW    TRUE)
  FetchContent_MakeAvailable(Catch2)
endif()

if(AMPLAB_BUILD_DESKTOP)
  # JUCE (AGPLv3 or commercial JUCE 9 licence) 9.0.7 = ae9ad0d7bc5f7a96d11c69b23c1560132aadb99a
  FetchContent_Declare(JUCE
    GIT_REPOSITORY https://github.com/juce-framework/JUCE.git
    GIT_TAG        9.0.7
    GIT_SHALLOW    TRUE)
  FetchContent_MakeAvailable(JUCE)
endif()
