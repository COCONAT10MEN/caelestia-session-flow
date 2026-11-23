cmake_minimum_required(VERSION 3.22)
project(caelestia-session-flow-effect LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(ECM 6.0.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

find_package(Qt6 6.6.0 REQUIRED COMPONENTS Core Gui DBus Widgets Quick)
find_package(KF6 6.0.0 REQUIRED COMPONENTS Config CoreAddons)
# Built against this exact KWin; rebuild after KWin updates.
find_package(KWin REQUIRED)

kcoreaddons_add_plugin(caelestia_sessionflow
    SOURCES src/main.cpp src/sessionflow.cpp
    INSTALL_NAMESPACE "kwin/effects/plugins")

target_link_libraries(caelestia_sessionflow PRIVATE
    Qt6::Core Qt6::Gui Qt6::DBus
    KF6::ConfigCore KF6::CoreAddons
    KWin::kwin)
