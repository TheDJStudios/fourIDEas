/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "Toolchain.hpp"

#include <cstdlib>
#include <sstream>
#include <unordered_set>

namespace fourideas::core {

namespace {

std::vector<std::filesystem::path> split_path_env() {
    std::vector<std::filesystem::path> paths;
    const char* pathEnv = std::getenv("PATH");
    if (!pathEnv) {
        return paths;
    }

#ifdef _WIN32
    const char separator = ';';
#else
    const char separator = ':';
#endif

    std::stringstream stream(pathEnv);
    std::string item;
    while (std::getline(stream, item, separator)) {
        if (!item.empty()) {
            paths.emplace_back(item);
        }
    }
    return paths;
}

bool executable_exists(const std::filesystem::path& path) {
    std::error_code error;
    return std::filesystem::exists(path, error) && !std::filesystem::is_directory(path, error);
}

std::vector<std::string> executable_names(const std::string& name) {
#ifdef _WIN32
    return {name + ".exe", name + ".cmd", name + ".bat", name};
#else
    return {name};
#endif
}

}  // namespace

std::vector<std::filesystem::path> default_tool_search_paths(const std::vector<std::filesystem::path>& customPaths) {
    std::vector<std::filesystem::path> paths = customPaths;
    std::vector<std::filesystem::path> pathEnv = split_path_env();
    paths.insert(paths.end(), pathEnv.begin(), pathEnv.end());

#ifdef __APPLE__
    paths.emplace_back("/opt/homebrew/bin");
    paths.emplace_back("/usr/local/bin");
    paths.emplace_back("/usr/bin");
    paths.emplace_back("/bin");
    paths.emplace_back("/Library/Developer/CommandLineTools/usr/bin");
    paths.emplace_back("/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin");
#elif defined(_WIN32)
    paths.emplace_back("C:/Program Files/CMake/bin");
    paths.emplace_back("C:/Program Files/Git/cmd");
    paths.emplace_back("C:/Program Files/LLVM/bin");
#else
    paths.emplace_back("/usr/local/bin");
    paths.emplace_back("/usr/bin");
    paths.emplace_back("/bin");
    paths.emplace_back("/snap/bin");
#endif

    std::vector<std::filesystem::path> unique;
    std::unordered_set<std::string> seen;
    for (const auto& path : paths) {
        if (path.empty()) {
            continue;
        }
        std::string key = path.lexically_normal().string();
        if (seen.insert(key).second) {
            unique.push_back(path);
        }
    }
    return unique;
}

ToolInfo discover_executable(const std::string& name, const std::vector<std::filesystem::path>& customPaths) {
    ToolInfo info;
    info.name = name;
    info.setupHint = missing_tool_guidance(name);

    for (const std::filesystem::path& directory : default_tool_search_paths(customPaths)) {
        for (const std::string& executableName : executable_names(name)) {
            std::filesystem::path candidate = directory / executableName;
            if (executable_exists(candidate)) {
                info.path = candidate;
                info.found = true;
                return info;
            }
        }
    }
    return info;
}

ToolchainSnapshot discover_developer_tools(const std::vector<std::filesystem::path>& customPaths) {
    ToolchainSnapshot snapshot;
    const std::vector<std::string> names = {
        "cmake", "ninja", "make", "python3", "python", "pip", "git", "clang", "clang++",
        "gcc", "g++", "lldb", "gdb"
    };
    for (const std::string& name : names) {
        snapshot.tools.push_back(discover_executable(name, customPaths));
    }
    return snapshot;
}

std::string missing_tool_guidance(const std::string& name) {
    if (name == "cmake") {
        return "Install CMake and add it to PATH. On macOS, Homebrew users can run: brew install cmake.";
    }
    if (name == "ninja") {
        return "Install Ninja for faster CMake builds. On macOS: brew install ninja.";
    }
    if (name == "python3" || name == "python" || name == "pip") {
        return "Install Python 3 from python.org, Homebrew, your OS package manager, or configure a custom interpreter path.";
    }
    if (name == "git") {
        return "Install Git or Xcode Command Line Tools, then ensure git is available on PATH.";
    }
    if (name == "clang" || name == "clang++" || name == "lldb") {
        return "Install Xcode Command Line Tools on macOS or LLVM on your platform.";
    }
    if (name == "gcc" || name == "g++" || name == "gdb" || name == "make") {
        return "Install your platform build tools and add them to PATH.";
    }
    return "Install this tool and add it to PATH, or configure its location in Settings.";
}

}  // namespace fourideas::core
