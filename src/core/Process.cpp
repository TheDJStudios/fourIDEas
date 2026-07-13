#include "Process.hpp"

#include <array>
#include <cstdio>
#include <sstream>

#ifdef _WIN32
#include <windows.h>
#else
#include <sys/wait.h>
#endif

namespace fourideas::core {

std::string shell_quote(const std::string& value) {
#ifdef _WIN32
    std::string result = "\"";
    for (char ch : value) {
        if (ch == '"' || ch == '\\') {
            result.push_back('\\');
        }
        result.push_back(ch);
    }
    result.push_back('"');
    return result;
#else
    std::string result = "'";
    for (char ch : value) {
        if (ch == '\'') {
            result += "'\\''";
        } else {
            result.push_back(ch);
        }
    }
    result.push_back('\'');
    return result;
#endif
}

std::string shell_quote(const std::filesystem::path& value) {
    return shell_quote(value.string());
}

std::string join_shell_args(const std::vector<std::string>& args) {
    std::ostringstream command;
    for (std::size_t index = 0; index < args.size(); ++index) {
        if (index != 0) {
            command << ' ';
        }
        command << shell_quote(args[index]);
    }
    return command.str();
}

ProcessResult run_command(const std::string& command) {
    ProcessResult result;
    std::array<char, 4096> buffer{};

#ifdef _WIN32
    FILE* pipe = _popen((command + " 2>&1").c_str(), "r");
#else
    FILE* pipe = popen((command + " 2>&1").c_str(), "r");
#endif

    if (!pipe) {
        result.output = "Unable to start process.";
        return result;
    }

    while (fgets(buffer.data(), static_cast<int>(buffer.size()), pipe) != nullptr) {
        result.output += buffer.data();
    }

#ifdef _WIN32
    result.exitCode = _pclose(pipe);
#else
    result.exitCode = pclose(pipe);
    if (WIFEXITED(result.exitCode)) {
        result.exitCode = WEXITSTATUS(result.exitCode);
    }
#endif

    return result;
}

ProcessResult run_command_in_directory(const std::string& command, const std::filesystem::path& workingDirectory) {
    if (workingDirectory.empty()) {
        return run_command(command);
    }

#ifdef _WIN32
    return run_command("cd /d " + shell_quote(workingDirectory) + " && " + command);
#else
    return run_command("cd " + shell_quote(workingDirectory) + " && " + command);
#endif
}

}  // namespace fourideas::core
