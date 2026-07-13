#pragma once

#include <filesystem>
#include <string>
#include <vector>

namespace fourideas::core {

struct ProcessResult {
    int exitCode = -1;
    std::string output;
};

std::string shell_quote(const std::string& value);
std::string shell_quote(const std::filesystem::path& value);
ProcessResult run_command(const std::string& command);
ProcessResult run_command_in_directory(const std::string& command, const std::filesystem::path& workingDirectory);
std::string join_shell_args(const std::vector<std::string>& args);

}  // namespace fourideas::core
