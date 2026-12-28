cmake_minimum_required(VERSION 3.20)
project(bloom-decoration VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui)
find_package(KDecoration3 REQUIRED)
find_package(KF6CoreAddons REQUIRED)

# KWin loads decorations from <Qt plugin dir>/org.kde.kdecoration3/.
add_library(bloomdecoration MODULE src/decoration.cpp src/decoration.h)
# K_PLUGIN_FACTORY_WITH_JSON finds bloom.json next to the sources or in the include path.
target_link_libraries(bloomdecoration PRIVATE Qt6::Core Qt6::Gui KDecoration3::KDecoration KF6::CoreAddons)
set_target_properties(bloomdecoration PROPERTIES
    PREFIX ""
    OUTPUT_NAME "dev.bloom.decoration"
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/plugins/org.kde.kdecoration3")
target_include_directories(bloomdecoration PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})

install(TARGETS bloomdecoration DESTINATION lib/qt6/plugins/org.kde.kdecoration3)
install(FILES bloom-decoration.hook DESTINATION share/libalpm/hooks)
