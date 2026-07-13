#include "ProjectModel.hpp"

#include <algorithm>

namespace fourideas::core {

namespace {

bool wildcard_match(const std::string& value, const std::string& pattern) {
    if (pattern.size() >= 2 && pattern.substr(pattern.size() - 2) == "-*") {
        return value.rfind(pattern.substr(0, pattern.size() - 1), 0) == 0;
    }
    if (!pattern.empty() && pattern.back() == '*') {
        return value.rfind(pattern.substr(0, pattern.size() - 1), 0) == 0;
    }
    return value == pattern;
}

bool should_skip(const std::filesystem::path& path, const ProjectTreeOptions& options) {
    const std::string name = path.filename().string();
    if (!options.showHiddenFiles && !name.empty() && name.front() == '.') {
        return true;
    }
    for (const std::string& exclusion : options.exclusions) {
        if (wildcard_match(name, exclusion)) {
            return true;
        }
    }
    return false;
}

FileNode load_node(const std::filesystem::path& path, const ProjectTreeOptions& options) {
    FileNode node;
    node.name = path.filename().empty() ? path.string() : path.filename().string();
    node.path = path;
    node.directory = std::filesystem::is_directory(path);

    if (!node.directory) {
        return node;
    }

    for (const auto& entry : std::filesystem::directory_iterator(path)) {
        if (should_skip(entry.path(), options)) {
            continue;
        }
        node.children.push_back(load_node(entry.path(), options));
    }

    std::sort(node.children.begin(), node.children.end(), [](const FileNode& left, const FileNode& right) {
        if (left.directory != right.directory) {
            return left.directory > right.directory;
        }
        return left.name < right.name;
    });

    return node;
}

void flatten_children(const FileNode& node, int depth, const std::set<std::filesystem::path>& collapsedDirectories, std::vector<FlatFileEntry>& entries) {
    for (const FileNode& child : node.children) {
        FlatFileEntry entry;
        entry.depth = depth;
        entry.directory = child.directory;
        entry.path = child.path;
        entry.label = std::string(static_cast<std::size_t>(depth) * 2, ' ');
        entry.label += child.directory ? "[DIR] " : "      ";
        entry.label += child.name;
        entries.push_back(entry);

        if (child.directory && collapsedDirectories.find(child.path) == collapsedDirectories.end()) {
            flatten_children(child, depth + 1, collapsedDirectories, entries);
        }
    }
}

}  // namespace

FileNode load_project_tree(const std::filesystem::path& root, const ProjectTreeOptions& options) {
    return load_node(root, options);
}

std::vector<FlatFileEntry> flatten_project_tree(const FileNode& root, const std::set<std::filesystem::path>& collapsedDirectories) {
    std::vector<FlatFileEntry> entries;
    flatten_children(root, 0, collapsedDirectories, entries);
    return entries;
}

std::string relative_display_path(const std::filesystem::path& root, const std::filesystem::path& path) {
    std::error_code error;
    std::filesystem::path relative = std::filesystem::relative(path, root, error);
    if (error) {
        return path.string();
    }
    return relative.string();
}

bool is_excluded_project_path(const std::filesystem::path& path, const ProjectTreeOptions& options) {
    return should_skip(path, options);
}

}  // namespace fourideas::core
