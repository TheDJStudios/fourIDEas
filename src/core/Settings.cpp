/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "Settings.hpp"

#include "FileService.hpp"

#include <cctype>
#include <fstream>
#include <sstream>

namespace fourideas::core {

namespace {

std::string json_escape(const std::string& value) {
    std::string escaped;
    for (char ch : value) {
        switch (ch) {
            case '\\': escaped += "\\\\"; break;
            case '"': escaped += "\\\""; break;
            case '\n': escaped += "\\n"; break;
            case '\r': escaped += "\\r"; break;
            case '\t': escaped += "\\t"; break;
            default: escaped.push_back(ch); break;
        }
    }
    return escaped;
}

std::string extract_string(const std::string& json, const std::string& key, const std::string& fallback) {
    std::string needle = "\"" + key + "\"";
    std::size_t keyPos = json.find(needle);
    if (keyPos == std::string::npos) {
        return fallback;
    }
    std::size_t colon = json.find(':', keyPos);
    std::size_t quote = json.find('"', colon == std::string::npos ? keyPos : colon);
    if (quote == std::string::npos) {
        return fallback;
    }
    std::string result;
    bool escaping = false;
    for (std::size_t i = quote + 1; i < json.size(); ++i) {
        char ch = json[i];
        if (escaping) {
            result.push_back(ch);
            escaping = false;
        } else if (ch == '\\') {
            escaping = true;
        } else if (ch == '"') {
            return result;
        } else {
            result.push_back(ch);
        }
    }
    return fallback;
}

int extract_int(const std::string& json, const std::string& key, int fallback) {
    std::string needle = "\"" + key + "\"";
    std::size_t keyPos = json.find(needle);
    if (keyPos == std::string::npos) {
        return fallback;
    }
    std::size_t colon = json.find(':', keyPos);
    if (colon == std::string::npos) {
        return fallback;
    }
    while (++colon < json.size() && std::isspace(static_cast<unsigned char>(json[colon]))) {
    }
    try {
        return std::stoi(json.substr(colon));
    } catch (...) {
        return fallback;
    }
}

bool extract_bool(const std::string& json, const std::string& key, bool fallback) {
    std::string needle = "\"" + key + "\"";
    std::size_t keyPos = json.find(needle);
    if (keyPos == std::string::npos) {
        return fallback;
    }
    std::size_t colon = json.find(':', keyPos);
    if (colon == std::string::npos) {
        return fallback;
    }
    std::string tail = json.substr(colon + 1, 8);
    if (tail.find("true") != std::string::npos) {
        return true;
    }
    if (tail.find("false") != std::string::npos) {
        return false;
    }
    return fallback;
}

}  // namespace

AppSettings load_settings(const AppPaths& paths) {
    AppSettings settings;
    if (!std::filesystem::exists(paths.settingsFile)) {
        return settings;
    }

    std::string json = read_text_file(paths.settingsFile);
    settings.theme = extract_string(json, "theme", settings.theme);
    settings.selectedBottomPanel = extract_string(json, "selectedBottomPanel", settings.selectedBottomPanel);
    settings.showHiddenFiles = extract_bool(json, "showHiddenFiles", settings.showHiddenFiles);
    settings.editor.fontFamily = extract_string(json, "fontFamily", settings.editor.fontFamily);
    settings.editor.fontSize = extract_int(json, "fontSize", settings.editor.fontSize);
    settings.editor.tabWidth = extract_int(json, "tabWidth", settings.editor.tabWidth);
    settings.editor.insertSpaces = extract_bool(json, "insertSpaces", settings.editor.insertSpaces);
    settings.editor.wordWrap = extract_bool(json, "wordWrap", settings.editor.wordWrap);
    settings.editor.minimap = extract_bool(json, "minimap", settings.editor.minimap);
    settings.bottomPanelHeight = static_cast<double>(extract_int(json, "bottomPanelHeight", static_cast<int>(settings.bottomPanelHeight)));
    return settings;
}

void save_settings(const AppPaths& paths, const AppSettings& settings) {
    std::filesystem::create_directories(paths.settingsFile.parent_path());
    std::filesystem::path temporary = paths.settingsFile;
    temporary += ".tmp";
    write_text_file(temporary, settings_to_json(settings));
    std::error_code error;
    std::filesystem::rename(temporary, paths.settingsFile, error);
    if (error) {
        std::filesystem::remove(paths.settingsFile, error);
        std::filesystem::rename(temporary, paths.settingsFile, error);
    }
}

std::string settings_to_json(const AppSettings& settings) {
    std::ostringstream json;
    json << "{\n"
         << "  \"theme\": \"" << json_escape(settings.theme) << "\",\n"
         << "  \"bottomPanelHeight\": " << static_cast<int>(settings.bottomPanelHeight) << ",\n"
         << "  \"showHiddenFiles\": " << (settings.showHiddenFiles ? "true" : "false") << ",\n"
         << "  \"selectedBottomPanel\": \"" << json_escape(settings.selectedBottomPanel) << "\",\n"
         << "  \"editor\": {\n"
         << "    \"fontFamily\": \"" << json_escape(settings.editor.fontFamily) << "\",\n"
         << "    \"fontSize\": " << settings.editor.fontSize << ",\n"
         << "    \"tabWidth\": " << settings.editor.tabWidth << ",\n"
         << "    \"insertSpaces\": " << (settings.editor.insertSpaces ? "true" : "false") << ",\n"
         << "    \"wordWrap\": " << (settings.editor.wordWrap ? "true" : "false") << ",\n"
         << "    \"minimap\": " << (settings.editor.minimap ? "true" : "false") << "\n"
         << "  }\n"
         << "}\n";
    return json.str();
}

}  // namespace fourideas::core
