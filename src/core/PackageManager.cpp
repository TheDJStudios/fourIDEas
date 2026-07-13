#include "PackageManager.hpp"

#include "FileService.hpp"

namespace fourideas::core {

namespace {

void append_repository_scripts(std::vector<PackageRepository>& repositories, const std::filesystem::path& directory) {
    if (!std::filesystem::exists(directory)) {
        return;
    }

    for (const auto& entry : std::filesystem::directory_iterator(directory)) {
        if (!entry.is_regular_file() || entry.path().extension() != ".py") {
            continue;
        }

        PackageRepository repository;
        repository.name = entry.path().stem().string();
        repository.scriptPath = entry.path();
        repository.builtin = false;
        repositories.push_back(repository);
    }
}

}  // namespace

std::vector<PackageRepository> scan_package_repositories(const std::filesystem::path& projectRoot) {
    return scan_package_repositories(projectRoot, default_app_paths());
}

std::vector<PackageRepository> scan_package_repositories(const std::filesystem::path& projectRoot, const AppPaths& appPaths) {
    ensure_project_layout(projectRoot);

    std::vector<PackageRepository> repositories;
    repositories.push_back({"pip", {}, true});
    append_repository_scripts(repositories, projectRoot / ".fourideas" / "package_repositories");
    append_repository_scripts(repositories, appPaths.packageMetadataDirectory / "package_repositories");
    return repositories;
}

ProcessResult install_package(const PythonEnvironment& environment, const PackageRepository& repository, const std::string& packageName) {
    if (packageName.empty()) {
        return {-1, "Package name cannot be empty."};
    }

    if (environment.pythonExecutable.empty()) {
        return {-1, "Python was not found on PATH."};
    }

    if (repository.builtin) {
        return run_command_in_directory(
            shell_quote(environment.pythonExecutable) + " -m pip install " + shell_quote(packageName),
            environment.projectRoot
        );
    }

    return run_package_repository_plugin(environment, repository, "install", {packageName});
}

ProcessResult uninstall_package(const PythonEnvironment& environment, const std::string& packageName) {
    if (packageName.empty()) {
        return {-1, "Package name cannot be empty."};
    }
    if (environment.pythonExecutable.empty()) {
        return {-1, "Python was not found on PATH."};
    }
    return run_command_in_directory(
        shell_quote(environment.pythonExecutable) + " -m pip uninstall -y " + shell_quote(packageName),
        environment.projectRoot
    );
}

ProcessResult upgrade_package(const PythonEnvironment& environment, const PackageRepository& repository, const std::string& packageName) {
    if (packageName.empty()) {
        return {-1, "Package name cannot be empty."};
    }
    if (environment.pythonExecutable.empty()) {
        return {-1, "Python was not found on PATH."};
    }
    if (repository.builtin) {
        return run_command_in_directory(
            shell_quote(environment.pythonExecutable) + " -m pip install --upgrade " + shell_quote(packageName),
            environment.projectRoot
        );
    }
    return run_package_repository_plugin(environment, repository, "upgrade", {packageName});
}

ProcessResult list_installed_packages(const PythonEnvironment& environment) {
    if (environment.pythonExecutable.empty()) {
        return {-1, "Python was not found on PATH."};
    }

    return run_command_in_directory(shell_quote(environment.pythonExecutable) + " -m pip list", environment.projectRoot);
}

ProcessResult show_package_details(const PythonEnvironment& environment, const std::string& packageName) {
    if (packageName.empty()) {
        return {-1, "Package name cannot be empty."};
    }
    if (environment.pythonExecutable.empty()) {
        return {-1, "Python was not found on PATH."};
    }
    return run_command_in_directory(
        shell_quote(environment.pythonExecutable) + " -m pip show " + shell_quote(packageName),
        environment.projectRoot
    );
}

ProcessResult run_package_repository_plugin(
    const PythonEnvironment& environment,
    const PackageRepository& repository,
    const std::string& action,
    const std::vector<std::string>& args
) {
    if (repository.builtin) {
        return {-1, "The built-in pip repository is not a plugin."};
    }
    if (environment.pythonExecutable.empty()) {
        return {-1, "Python was not found on PATH."};
    }
    if (!std::filesystem::exists(repository.scriptPath)) {
        return {-1, "Repository plugin script does not exist: " + repository.scriptPath.string()};
    }

    std::vector<std::string> commandArgs;
    commandArgs.push_back(environment.pythonExecutable);
    commandArgs.push_back(repository.scriptPath.string());
    commandArgs.push_back(action);
    for (const std::string& arg : args) {
        commandArgs.push_back(arg);
    }

    return run_command_in_directory(join_shell_args(commandArgs), environment.projectRoot);
}

}  // namespace fourideas::core
