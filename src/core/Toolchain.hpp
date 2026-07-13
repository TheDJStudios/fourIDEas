/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include <filesystem>
#include <string>
#include <vector>

namespace fourideas::core {

struct ToolInfo {
    std::string name;
    std::filesystem::path path;
    bool found = false;
    std::string setupHint;
};

struct ToolchainSnapshot {
    std::vector<ToolInfo> tools;
};

std::vector<std::filesystem::path> default_tool_search_paths(const std::vector<std::filesystem::path>& customPaths = {});
ToolInfo discover_executable(const std::string& name, const std::vector<std::filesystem::path>& customPaths = {});
ToolchainSnapshot discover_developer_tools(const std::vector<std::filesystem::path>& customPaths = {});
std::string missing_tool_guidance(const std::string& name);

}  // namespace fourideas::core
