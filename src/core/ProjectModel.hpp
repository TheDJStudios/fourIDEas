#pragma once

#include <filesystem>
#include <set>
#include <string>
#include <vector>

namespace fourideas::core {

struct FileNode {
    std::string name;
    std::filesystem::path path;
    bool directory = false;
    std::vector<FileNode> children;
};

struct FlatFileEntry {
    std::string label;
    std::filesystem::path path;
    bool directory = false;
    int depth = 0;
};

struct ProjectTreeOptions {
    bool showHiddenFiles = false;
    std::vector<std::string> exclusions = {
        ".git", ".idea", ".vscode", ".fourideas", "node_modules", ".venv", "venv",
        "build", "__pycache__", ".DS_Store"
    };
};

FileNode load_project_tree(const std::filesystem::path& root, const ProjectTreeOptions& options = {});
std::vector<FlatFileEntry> flatten_project_tree(const FileNode& root, const std::set<std::filesystem::path>& collapsedDirectories = {});
std::string relative_display_path(const std::filesystem::path& root, const std::filesystem::path& path);
bool is_excluded_project_path(const std::filesystem::path& path, const ProjectTreeOptions& options);

}  // namespace fourideas::core
