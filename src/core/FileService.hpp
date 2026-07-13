#pragma once

#include <filesystem>
#include <string>

namespace fourideas::core {

void ensure_project_layout(const std::filesystem::path& projectRoot);
std::string read_text_file(const std::filesystem::path& path);
void write_text_file(const std::filesystem::path& path, const std::string& contents);
void atomic_write_text_file(const std::filesystem::path& path, const std::string& contents);
std::filesystem::path create_file(const std::filesystem::path& projectRoot, const std::string& relativePath);
std::filesystem::path create_folder(const std::filesystem::path& projectRoot, const std::string& relativePath);
std::filesystem::path rename_path(const std::filesystem::path& projectRoot, const std::filesystem::path& path, const std::string& newName);
std::filesystem::path duplicate_path(const std::filesystem::path& projectRoot, const std::filesystem::path& path);
void delete_path(const std::filesystem::path& projectRoot, const std::filesystem::path& path);
bool is_inside_directory(const std::filesystem::path& child, const std::filesystem::path& parent);

}  // namespace fourideas::core
