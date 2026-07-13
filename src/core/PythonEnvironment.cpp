#include "PythonEnvironment.hpp"

#include "FileService.hpp"
#include "Process.hpp"
#include "Toolchain.hpp"

namespace fourideas::core {

namespace {

std::filesystem::path venv_python_path(const std::filesystem::path& root, const std::string& directoryName) {
#ifdef _WIN32
    return root / directoryName / "Scripts" / "python.exe";
#else
    return root / directoryName / "bin" / "python";
#endif
}

}  // namespace

std::vector<PythonEnvironment> discover_python_environments(const std::filesystem::path& projectRoot) {
    std::vector<PythonEnvironment> environments;

    std::filesystem::path configuredInterpreter = projectRoot / ".fourideas" / "python-interpreter.txt";
    if (std::filesystem::exists(configuredInterpreter)) {
        std::string interpreter = read_text_file(configuredInterpreter);
        while (!interpreter.empty() && (interpreter.back() == '\n' || interpreter.back() == '\r')) {
            interpreter.pop_back();
        }
        if (!interpreter.empty() && std::filesystem::exists(interpreter)) {
            PythonEnvironment environment;
            environment.projectRoot = projectRoot;
            environment.venvPath = std::filesystem::path(interpreter).parent_path().parent_path();
            environment.pythonExecutable = interpreter;
            environment.displayName = "configured (" + interpreter + ")";
            environment.usingVirtualEnvironment = true;
            environments.push_back(environment);
        }
    }

    for (const std::string& name : {".venv", "venv"}) {
        std::filesystem::path candidate = venv_python_path(projectRoot, name);
        if (std::filesystem::exists(candidate)) {
            PythonEnvironment environment;
            environment.projectRoot = projectRoot;
            environment.venvPath = projectRoot / name;
            environment.pythonExecutable = candidate.string();
            environment.displayName = name + " (" + candidate.string() + ")";
            environment.usingVirtualEnvironment = true;
            environments.push_back(environment);
        }
    }

    for (const std::string& name : {"python3", "python"}) {
        ToolInfo tool = discover_executable(name);
        if (tool.found) {
            PythonEnvironment environment;
            environment.projectRoot = projectRoot;
            environment.venvPath = projectRoot / ".venv";
            environment.pythonExecutable = tool.path.string();
            environment.displayName = name + " (" + tool.path.string() + ")";
            environment.usingVirtualEnvironment = false;
            environments.push_back(environment);
        }
    }

    return environments;
}

PythonEnvironment discover_python_environment(const std::filesystem::path& projectRoot) {
    std::vector<PythonEnvironment> environments = discover_python_environments(projectRoot);
    if (!environments.empty()) {
        return environments.front();
    }

    PythonEnvironment environment;
    environment.projectRoot = projectRoot;
    environment.venvPath = projectRoot / ".venv";
    environment.displayName = "No Python interpreter found";
    return environment;
}

ProcessResult create_virtual_environment(const std::filesystem::path& projectRoot, const std::string& interpreter) {
    std::string executable = interpreter;
    if (executable.empty()) {
        ToolInfo python3 = discover_executable("python3");
        executable = python3.found ? python3.path.string() : discover_python_environment(projectRoot).pythonExecutable;
    }
    if (executable.empty()) {
        return {-1, "Python was not found on PATH."};
    }

    return run_command_in_directory(
        shell_quote(executable) + " -m venv " + shell_quote(projectRoot / ".venv"),
        projectRoot
    );
}

ProcessResult run_python_file(const PythonEnvironment& environment, const std::filesystem::path& file) {
    if (environment.pythonExecutable.empty()) {
        return {-1, "Python was not found on PATH."};
    }

    return run_command_in_directory(shell_quote(environment.pythonExecutable) + " " + shell_quote(file), environment.projectRoot);
}

}  // namespace fourideas::core
