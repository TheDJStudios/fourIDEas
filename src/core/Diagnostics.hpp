/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include <filesystem>
#include <string>
#include <vector>

namespace fourideas::core {

enum class DiagnosticSeverity {
    Info,
    Warning,
    Error
};

struct Diagnostic {
    DiagnosticSeverity severity = DiagnosticSeverity::Info;
    std::filesystem::path file;
    int line = 0;
    int column = 0;
    std::string message;
    std::string source;
    std::string code;
};

std::vector<Diagnostic> parse_compiler_diagnostics(const std::string& output);
std::string diagnostic_severity_label(DiagnosticSeverity severity);

}  // namespace fourideas::core
