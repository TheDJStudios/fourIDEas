/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include "AppPaths.hpp"

#include <filesystem>
#include <string>
#include <vector>

namespace fourideas::core {

struct EditorSettings {
    std::string fontFamily = "Menlo";
    int fontSize = 13;
    int tabWidth = 4;
    bool insertSpaces = true;
    bool wordWrap = false;
    bool minimap = false;
};

struct AppSettings {
    std::string theme = "dark";
    double bottomPanelHeight = 240.0;
    bool showHiddenFiles = false;
    std::string selectedBottomPanel = "Terminal";
    EditorSettings editor;
    std::vector<std::filesystem::path> recentProjects;
    std::vector<std::filesystem::path> customToolPaths;
};

AppSettings load_settings(const AppPaths& paths);
void save_settings(const AppPaths& paths, const AppSettings& settings);
std::string settings_to_json(const AppSettings& settings);

}  // namespace fourideas::core
