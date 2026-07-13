#pragma once

#include "Process.hpp"

#include <filesystem>
#include <string>

namespace fourideas::core {

struct PythonEnvironment {
    std::filesystem::path projectRoot;
    std::filesystem::path venvPath;
    std::string pythonExecutable;
    std::string displayName;
    bool usingVirtualEnvironment = false;
};

std::vector<PythonEnvironment> discover_python_environments(const std::filesystem::path& projectRoot);
PythonEnvironment discover_python_environment(const std::filesystem::path& projectRoot);
ProcessResult create_virtual_environment(const std::filesystem::path& projectRoot, const std::string& interpreter = {});
ProcessResult run_python_file(const PythonEnvironment& environment, const std::filesystem::path& file);

}  // namespace fourideas::core
