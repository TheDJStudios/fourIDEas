#include "FileService.hpp"

#include <fstream>
#include <sstream>
#include <stdexcept>

namespace fourideas::core {

namespace {

std::filesystem::path checked_project_path(const std::filesystem::path& projectRoot, const std::string& relativePath) {
    if (relativePath.empty()) {
        throw std::runtime_error("Path cannot be empty.");
    }

    std::filesystem::path target = std::filesystem::weakly_canonical(projectRoot / relativePath);
    std::filesystem::path root = std::filesystem::weakly_canonical(projectRoot);
    if (!is_inside_directory(target, root)) {
        throw std::runtime_error("Path must stay inside the current project.");
    }
    return target;
}

}  // namespace

void ensure_project_layout(const std::filesystem::path& projectRoot) {
    if (projectRoot.empty()) {
        throw std::runtime_error("Cannot create project metadata because no project is open.");
    }
    std::filesystem::path root = std::filesystem::weakly_canonical(projectRoot);
    if (root == std::filesystem::path("/") || root.root_path() == root) {
        throw std::runtime_error("Refusing to create fourIDEas project metadata at unsafe project root: " + root.string());
    }
    std::filesystem::create_directories(projectRoot / ".fourideas" / "package_repositories");
}

std::string read_text_file(const std::filesystem::path& path) {
    std::ifstream input(path, std::ios::binary);
    if (!input) {
        throw std::runtime_error("Unable to open file for reading: " + path.string());
    }

    std::ostringstream contents;
    contents << input.rdbuf();
    return contents.str();
}

void write_text_file(const std::filesystem::path& path, const std::string& contents) {
    std::ofstream output(path, std::ios::binary | std::ios::trunc);
    if (!output) {
        throw std::runtime_error("Unable to open file for writing: " + path.string());
    }

    output << contents;
}

void atomic_write_text_file(const std::filesystem::path& path, const std::string& contents) {
    std::filesystem::path temporary = path;
    temporary += ".fourideas-tmp";
    write_text_file(temporary, contents);

    std::error_code error;
    std::filesystem::rename(temporary, path, error);
    if (error) {
        std::filesystem::remove(path, error);
        std::filesystem::rename(temporary, path, error);
    }
    if (error) {
        throw std::runtime_error("Unable to atomically save file " + path.string() + ": " + error.message());
    }
}

std::filesystem::path create_file(const std::filesystem::path& projectRoot, const std::string& relativePath) {
    std::filesystem::path target = checked_project_path(projectRoot, relativePath);
    std::filesystem::create_directories(target.parent_path());

    if (std::filesystem::exists(target)) {
        throw std::runtime_error("File already exists.");
    }

    std::ofstream output(target, std::ios::binary);
    if (!output) {
        throw std::runtime_error("Unable to create file: " + target.string());
    }

    return target;
}

std::filesystem::path create_folder(const std::filesystem::path& projectRoot, const std::string& relativePath) {
    std::filesystem::path target = checked_project_path(projectRoot, relativePath);
    std::filesystem::create_directories(target);
    return target;
}

std::filesystem::path rename_path(const std::filesystem::path& projectRoot, const std::filesystem::path& path, const std::string& newName) {
    if (newName.empty() || newName.find('/') != std::string::npos || newName.find('\\') != std::string::npos) {
        throw std::runtime_error("Rename expects a single file or folder name.");
    }
    std::filesystem::path root = std::filesystem::weakly_canonical(projectRoot);
    std::filesystem::path source = std::filesystem::weakly_canonical(path);
    if (!is_inside_directory(source, root)) {
        throw std::runtime_error("Path must stay inside the current project.");
    }
    std::filesystem::path target = source.parent_path() / newName;
    if (std::filesystem::exists(target)) {
        throw std::runtime_error("A file or folder with that name already exists.");
    }
    std::filesystem::rename(source, target);
    return target;
}

std::filesystem::path duplicate_path(const std::filesystem::path& projectRoot, const std::filesystem::path& path) {
    std::filesystem::path root = std::filesystem::weakly_canonical(projectRoot);
    std::filesystem::path source = std::filesystem::weakly_canonical(path);
    if (!is_inside_directory(source, root)) {
        throw std::runtime_error("Path must stay inside the current project.");
    }

    std::filesystem::path base = source.parent_path() / (source.stem().string() + " copy" + source.extension().string());
    std::filesystem::path target = base;
    int index = 2;
    while (std::filesystem::exists(target)) {
        target = source.parent_path() / (source.stem().string() + " copy " + std::to_string(index) + source.extension().string());
        ++index;
    }

    if (std::filesystem::is_directory(source)) {
        std::filesystem::copy(source, target, std::filesystem::copy_options::recursive);
    } else {
        std::filesystem::copy_file(source, target);
    }
    return target;
}

void delete_path(const std::filesystem::path& projectRoot, const std::filesystem::path& path) {
    std::filesystem::path root = std::filesystem::weakly_canonical(projectRoot);
    std::filesystem::path target = std::filesystem::weakly_canonical(path);
    if (!is_inside_directory(target, root)) {
        throw std::runtime_error("Path must stay inside the current project.");
    }
    if (target == root) {
        throw std::runtime_error("Refusing to delete the current project root.");
    }
    std::filesystem::remove_all(target);
}

bool is_inside_directory(const std::filesystem::path& child, const std::filesystem::path& parent) {
    auto childIt = child.begin();
    auto parentIt = parent.begin();

    for (; parentIt != parent.end(); ++parentIt, ++childIt) {
        if (childIt == child.end() || *childIt != *parentIt) {
            return false;
        }
    }

    return true;
}

}  // namespace fourideas::core
