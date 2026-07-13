/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include <filesystem>
#include <string>

namespace fourideas::core {

struct AppPaths {
    std::filesystem::path configDirectory;
    std::filesystem::path cacheDirectory;
    std::filesystem::path logsDirectory;
    std::filesystem::path extensionsDirectory;
    std::filesystem::path packageMetadataDirectory;
    std::filesystem::path recentProjectsFile;
    std::filesystem::path settingsFile;
    std::filesystem::path temporaryDirectory;
};

AppPaths default_app_paths();
void ensure_app_paths(const AppPaths& paths);
std::string app_paths_summary(const AppPaths& paths);

}  // namespace fourideas::core
