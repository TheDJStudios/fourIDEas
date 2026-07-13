#pragma once

#include "AppPaths.hpp"
#include "Process.hpp"
#include "PythonEnvironment.hpp"

#include <filesystem>
#include <string>
#include <vector>

namespace fourideas::core {

struct PackageRepository {
    std::string name;
    std::filesystem::path scriptPath;
    bool builtin = false;
};

std::vector<PackageRepository> scan_package_repositories(const std::filesystem::path& projectRoot);
std::vector<PackageRepository> scan_package_repositories(const std::filesystem::path& projectRoot, const AppPaths& appPaths);
ProcessResult install_package(const PythonEnvironment& environment, const PackageRepository& repository, const std::string& packageName);
ProcessResult uninstall_package(const PythonEnvironment& environment, const std::string& packageName);
ProcessResult upgrade_package(const PythonEnvironment& environment, const PackageRepository& repository, const std::string& packageName);
ProcessResult list_installed_packages(const PythonEnvironment& environment);
ProcessResult show_package_details(const PythonEnvironment& environment, const std::string& packageName);
ProcessResult run_package_repository_plugin(
    const PythonEnvironment& environment,
    const PackageRepository& repository,
    const std::string& action,
    const std::vector<std::string>& args
);

}  // namespace fourideas::core
