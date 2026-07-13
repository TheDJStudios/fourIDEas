/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "GitService.hpp"

#include <sstream>

namespace fourideas::core {

ProcessResult run_git(const std::filesystem::path& projectRoot, const std::filesystem::path& gitExecutable, const std::vector<std::string>& args) {
    std::vector<std::string> command;
    command.push_back(gitExecutable.string());
    command.insert(command.end(), args.begin(), args.end());
    return run_command_in_directory(join_shell_args(command), projectRoot);
}

GitStatus read_git_status(const std::filesystem::path& projectRoot, const std::filesystem::path& gitExecutable) {
    GitStatus status;
    ProcessResult root = run_git(projectRoot, gitExecutable, {"rev-parse", "--show-toplevel"});
    if (root.exitCode != 0) {
        status.error = root.output;
        return status;
    }

    status.repository = true;
    if (!root.output.empty() && root.output.back() == '\n') {
        root.output.pop_back();
    }
    status.root = root.output;

    ProcessResult branch = run_git(projectRoot, gitExecutable, {"branch", "--show-current"});
    status.branch = branch.output;
    while (!status.branch.empty() && (status.branch.back() == '\n' || status.branch.back() == '\r')) {
        status.branch.pop_back();
    }
    if (status.branch.empty()) {
        status.branch = "detached";
    }

    ProcessResult porcelain = run_git(projectRoot, gitExecutable, {"status", "--porcelain=v1"});
    std::stringstream stream(porcelain.output);
    std::string line;
    while (std::getline(stream, line)) {
        if (line.size() < 4) {
            continue;
        }
        GitFileStatus file;
        file.status = line.substr(0, 2);
        file.path = line.substr(3);
        status.files.push_back(file);
    }

    return status;
}

}  // namespace fourideas::core
