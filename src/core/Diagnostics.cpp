/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "Diagnostics.hpp"

#include <cctype>
#include <sstream>

namespace fourideas::core {

namespace {

bool parse_location_line(const std::string& line, Diagnostic& diagnostic) {
    std::size_t first = line.find(':');
    if (first == std::string::npos) {
        return false;
    }
    std::size_t second = line.find(':', first + 1);
    if (second == std::string::npos) {
        return false;
    }
    std::size_t third = line.find(':', second + 1);
    if (third == std::string::npos) {
        return false;
    }

    try {
        diagnostic.file = line.substr(0, first);
        diagnostic.line = std::stoi(line.substr(first + 1, second - first - 1));
        diagnostic.column = std::stoi(line.substr(second + 1, third - second - 1));
    } catch (...) {
        return false;
    }

    std::string rest = line.substr(third + 1);
    diagnostic.severity = rest.find("error") != std::string::npos ? DiagnosticSeverity::Error :
                          rest.find("warning") != std::string::npos ? DiagnosticSeverity::Warning :
                                                                       DiagnosticSeverity::Info;
    std::size_t message = rest.find(':');
    diagnostic.message = message == std::string::npos ? rest : rest.substr(message + 1);
    while (!diagnostic.message.empty() && std::isspace(static_cast<unsigned char>(diagnostic.message.front()))) {
        diagnostic.message.erase(diagnostic.message.begin());
    }
    diagnostic.source = "compiler";
    return true;
}

}  // namespace

std::vector<Diagnostic> parse_compiler_diagnostics(const std::string& output) {
    std::vector<Diagnostic> diagnostics;
    std::stringstream stream(output);
    std::string line;
    while (std::getline(stream, line)) {
        Diagnostic diagnostic;
        if (parse_location_line(line, diagnostic)) {
            diagnostics.push_back(diagnostic);
        }
    }
    return diagnostics;
}

std::string diagnostic_severity_label(DiagnosticSeverity severity) {
    switch (severity) {
        case DiagnosticSeverity::Error: return "Error";
        case DiagnosticSeverity::Warning: return "Warning";
        case DiagnosticSeverity::Info: return "Info";
    }
    return "Info";
}

}  // namespace fourideas::core
