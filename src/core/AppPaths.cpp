/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "AppPaths.hpp"

#include <cstdlib>
#include <sstream>
#include <stdexcept>
#include <vector>

namespace fourideas::core {

namespace {

std::filesystem::path env_path(const char* key) {
    const char* value = std::getenv(key);
    if (!value || !*value) {
        return {};
    }
    return std::filesystem::path(value);
}

std::filesystem::path home_directory() {
#ifdef _WIN32
    std::filesystem::path userProfile = env_path("USERPROFILE");
    if (!userProfile.empty()) {
        return userProfile;
    }
    std::filesystem::path drive = env_path("HOMEDRIVE");
    std::filesystem::path path = env_path("HOMEPATH");
    if (!drive.empty() && !path.empty()) {
        return drive / path;
    }
#else
    std::filesystem::path home = env_path("HOME");
    if (!home.empty()) {
        return home;
    }
#endif
    throw std::runtime_error("Unable to find a writable home directory for fourIDEas application data.");
}

void create_directory_checked(const std::filesystem::path& path) {
    if (path.empty() || path == std::filesystem::path("/") || path.root_path() == path) {
        throw std::runtime_error("Refusing to create application data directory at unsafe path: " + path.string());
    }

    std::error_code error;
    std::filesystem::create_directories(path, error);
    if (error) {
        throw std::runtime_error("Unable to create application data directory " + path.string() + ": " + error.message());
    }
}

}  // namespace

AppPaths default_app_paths() {
    AppPaths paths;

#ifdef _WIN32
    std::filesystem::path appData = env_path("APPDATA");
    std::filesystem::path localAppData = env_path("LOCALAPPDATA");
    if (appData.empty()) {
        appData = home_directory() / "AppData" / "Roaming";
    }
    if (localAppData.empty()) {
        localAppData = home_directory() / "AppData" / "Local";
    }
    paths.configDirectory = appData / "fourIDEas";
    paths.cacheDirectory = localAppData / "fourIDEas" / "Cache";
    paths.logsDirectory = localAppData / "fourIDEas" / "Logs";
#elif defined(__APPLE__)
    std::filesystem::path home = home_directory();
    paths.configDirectory = home / "Library" / "Application Support" / "fourIDEas";
    paths.cacheDirectory = home / "Library" / "Caches" / "fourIDEas";
    paths.logsDirectory = home / "Library" / "Logs" / "fourIDEas";
#else
    std::filesystem::path configHome = env_path("XDG_CONFIG_HOME");
    std::filesystem::path cacheHome = env_path("XDG_CACHE_HOME");
    if (configHome.empty()) {
        configHome = home_directory() / ".config";
    }
    if (cacheHome.empty()) {
        cacheHome = home_directory() / ".cache";
    }
    paths.configDirectory = configHome / "fourIDEas";
    paths.cacheDirectory = cacheHome / "fourIDEas";
    paths.logsDirectory = paths.cacheDirectory / "logs";
#endif

    paths.extensionsDirectory = paths.configDirectory / "extensions";
    paths.packageMetadataDirectory = paths.configDirectory / "package_metadata";
    paths.recentProjectsFile = paths.configDirectory / "recent-projects.json";
    paths.settingsFile = paths.configDirectory / "settings.json";
    paths.temporaryDirectory = std::filesystem::temp_directory_path() / "fourIDEas";
    return paths;
}

void ensure_app_paths(const AppPaths& paths) {
    create_directory_checked(paths.configDirectory);
    create_directory_checked(paths.cacheDirectory);
    create_directory_checked(paths.logsDirectory);
    create_directory_checked(paths.extensionsDirectory);
    create_directory_checked(paths.packageMetadataDirectory);
    create_directory_checked(paths.temporaryDirectory);
}

std::string app_paths_summary(const AppPaths& paths) {
    std::ostringstream summary;
    summary << "config: " << paths.configDirectory << '\n'
            << "cache: " << paths.cacheDirectory << '\n'
            << "logs: " << paths.logsDirectory << '\n'
            << "extensions: " << paths.extensionsDirectory << '\n'
            << "package metadata: " << paths.packageMetadataDirectory << '\n';
    return summary.str();
}

}  // namespace fourideas::core
