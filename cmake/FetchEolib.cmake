include(FetchContent)

# EOSERV_OFFLINE skips the download; eolib must already be populated in this build directory by a previous online
# configure (same behavior as googletest/bcrypt).
set(FETCHCONTENT_FULLY_DISCONNECTED ${EOSERV_OFFLINE} CACHE BOOL "" FORCE)
set(EOLIB_OFFLINE ${EOSERV_OFFLINE} CACHE BOOL "" FORCE)

FetchContent_Declare(
	eolib
	URL https://github.com/ethanmoffat/eolib-cpp/releases/download/v0.1.0-beta.8/eolib-0.1.0-beta.8-src.tar.gz
	URL_HASH SHA512=18ef168f308cda1a7fbf04d677fa2a64b13dd5cb43b6be543e8d36bd55f633293586c35781d88eb561f659af58a9a82a1d6d7bed7cb7a93a842fcd1c3ee371a5)

if(EOSERV_OFFLINE AND NOT EXISTS "${FETCHCONTENT_BASE_DIR}/eolib-src/CMakeLists.txt")
	message(FATAL_ERROR "EOSERV_OFFLINE is ON, but eolib has not been downloaded to ${FETCHCONTENT_BASE_DIR}/eolib-src. Configure this build directory once without EOSERV_OFFLINE.")
endif()

FetchContent_MakeAvailable(eolib)
