/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include <filesystem>
#include <map>
#include <string>
#include <vector>

namespace fourideas::run {

enum class RunConfigurationType {
    Python,
    CMakeExecutable,
    ShellCommand,
    Executable
};

struct RunConfiguration {
    std::string name = "Current File";
    RunConfigurationType type = RunConfigurationType::Python;
    std::filesystem::path executableOrScript;
    std::string arguments;
    std::filesystem::path workingDirectory;
    std::string interpreter;
    bool buildBeforeRun = false;
    bool useTerminal = false;
    std::map<std::string, std::string> environment;
};

struct ProjectConfiguration {
    std::vector<RunConfiguration> runConfigurations;
};

ProjectConfiguration load_project_configuration(const std::filesystem::path& projectRoot);
void save_project_configuration(const std::filesystem::path& projectRoot, const ProjectConfiguration& configuration);

}  // namespace fourideas::run
