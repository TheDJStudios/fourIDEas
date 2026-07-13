/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "RunConfiguration.hpp"

#include "core/FileService.hpp"

#include <sstream>

namespace fourideas::run {

namespace {

std::string json_escape(const std::string& value) {
    std::string escaped;
    for (char ch : value) {
        if (ch == '"' || ch == '\\') {
            escaped.push_back('\\');
        }
        escaped.push_back(ch);
    }
    return escaped;
}

}  // namespace

ProjectConfiguration load_project_configuration(const std::filesystem::path& projectRoot) {
    ProjectConfiguration configuration;
    std::filesystem::path file = projectRoot / ".fourideas" / "project.json";
    if (!std::filesystem::exists(file)) {
        configuration.runConfigurations.push_back({});
        return configuration;
    }
    configuration.runConfigurations.push_back({});
    return configuration;
}

void save_project_configuration(const std::filesystem::path& projectRoot, const ProjectConfiguration& configuration) {
    std::filesystem::create_directories(projectRoot / ".fourideas");
    std::ostringstream json;
    json << "{\n  \"runConfigurations\": [\n";
    for (std::size_t i = 0; i < configuration.runConfigurations.size(); ++i) {
        const RunConfiguration& run = configuration.runConfigurations[i];
        json << "    {\n"
             << "      \"name\": \"" << json_escape(run.name) << "\",\n"
             << "      \"arguments\": \"" << json_escape(run.arguments) << "\",\n"
             << "      \"buildBeforeRun\": " << (run.buildBeforeRun ? "true" : "false") << ",\n"
             << "      \"useTerminal\": " << (run.useTerminal ? "true" : "false") << "\n"
             << "    }" << (i + 1 == configuration.runConfigurations.size() ? "\n" : ",\n");
    }
    json << "  ]\n}\n";
    fourideas::core::atomic_write_text_file(projectRoot / ".fourideas" / "project.json", json.str());
}

}  // namespace fourideas::run
