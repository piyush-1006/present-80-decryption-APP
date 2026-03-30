cmake_minimum_required(VERSION 3.4.1)

# THIS IS THE MISSING LINE! It gives the project a name so Gradle doesn't crash.
project(native_bridge)

add_library( native_bridge
             SHARED
             src/main/cpp/native_bridge.cpp )

find_library( log-lib log )

target_link_libraries( native_bridge ${log-lib} )