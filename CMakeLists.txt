cmake_minimum_required(VERSION 3.21)
project(pie-menu VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Gui Qml Quick)

add_executable(pie-menu-host host.cpp)
target_link_libraries(pie-menu-host PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick)

# 把二进制直接输出到源码目录，和 Main.qml / run.sh / settings.json 待在一起
set_target_properties(pie-menu-host PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
)
