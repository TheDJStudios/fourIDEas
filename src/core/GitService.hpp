/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include "Process.hpp"

#include <filesystem>
#include <string>
#include <vector>

namespace fourideas::core {

struct GitFileStatus {
    std::filesystem::path path;
    std::string status;
};

struct GitStatus {
    bool repository = false;
    std::string branch;
    std::filesystem::path root;
    std::vector<GitFileStatus> files;
    std::string error;
};

GitStatus read_git_status(const std::filesystem::path& projectRoot, const std::filesystem::path& gitExecutable = "git");
ProcessResult run_git(const std::filesystem::path& projectRoot, const std::filesystem::path& gitExecutable, const std::vector<std::string>& args);

}  // namespace fourideas::core
