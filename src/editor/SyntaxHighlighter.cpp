/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "SyntaxHighlighter.hpp"

#include <algorithm>
#include <cctype>
#include <set>

namespace fourideas::editor {

namespace {

std::string lower_copy(std::string value) {
    std::transform(value.begin(), value.end(), value.begin(), [](unsigned char ch) {
        return static_cast<char>(std::tolower(ch));
    });
    return value;
}

bool word_char(char ch) {
    return std::isalnum(static_cast<unsigned char>(ch)) || ch == '_';
}

std::set<std::string> keywords_for_language(const std::string& language) {
    if (language == "Python") {
        return {"and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif",
                "else", "except", "False", "finally", "for", "from", "global", "if", "import", "in", "is",
                "lambda", "None", "nonlocal", "not", "or", "pass", "raise", "return", "True", "try", "while",
                "with", "yield"};
    }
    if (language == "JavaScript" || language == "TypeScript") {
        return {"async", "await", "break", "case", "catch", "class", "const", "continue", "debugger", "default",
                "delete", "do", "else", "export", "extends", "false", "finally", "for", "from", "function",
                "if", "import", "in", "instanceof", "let", "new", "null", "return", "switch", "this", "throw",
                "true", "try", "typeof", "var", "void", "while", "yield", "interface", "type"};
    }
    if (language == "CMake") {
        return {"add_executable", "add_library", "cmake_minimum_required", "project", "set", "if", "else", "endif",
                "target_link_libraries", "target_sources", "target_include_directories", "find_package"};
    }
    return {"alignas", "alignof", "auto", "bool", "break", "case", "catch", "char", "class", "const", "constexpr",
            "continue", "default", "delete", "do", "double", "else", "enum", "explicit", "extern", "false",
            "float", "for", "friend", "if", "inline", "int", "long", "namespace", "new", "noexcept", "nullptr",
            "private", "protected", "public", "return", "short", "sizeof", "static", "struct", "switch",
            "template", "this", "throw", "true", "try", "typedef", "typename", "using", "virtual", "void",
            "while"};
}

void push_token(std::vector<SyntaxToken>& tokens, std::size_t start, std::size_t end, SyntaxTokenKind kind) {
    if (end > start) {
        tokens.push_back({start, end - start, kind});
    }
}

}  // namespace

std::string language_for_path(const std::filesystem::path& path) {
    std::string name = lower_copy(path.filename().string());
    std::string ext = lower_copy(path.extension().string());
    if (name == "cmakelists.txt" || ext == ".cmake") return "CMake";
    if (ext == ".py") return "Python";
    if (ext == ".c" || ext == ".h") return "C";
    if (ext == ".cpp" || ext == ".cc" || ext == ".cxx" || ext == ".hpp" || ext == ".hh") return "C++";
    if (ext == ".json") return "JSON";
    if (ext == ".md" || ext == ".markdown") return "Markdown";
    if (ext == ".xml") return "XML";
    if (ext == ".html" || ext == ".htm") return "HTML";
    if (ext == ".css") return "CSS";
    if (ext == ".js" || ext == ".mjs") return "JavaScript";
    if (ext == ".ts" || ext == ".tsx") return "TypeScript";
    if (ext == ".sh" || ext == ".zsh" || ext == ".bash") return "Shell";
    if (ext == ".yml" || ext == ".yaml") return "YAML";
    if (ext == ".toml") return "TOML";
    return "Text";
}

std::vector<SyntaxToken> highlight_source(const std::string& text, const std::filesystem::path& path) {
    std::vector<SyntaxToken> tokens;
    std::string language = language_for_path(path);
    std::set<std::string> keywords = keywords_for_language(language);

    bool pythonLike = language == "Python" || language == "Shell" || language == "YAML" || language == "TOML";
    for (std::size_t i = 0; i < text.size();) {
        char ch = text[i];

        if ((pythonLike && ch == '#') || (!pythonLike && ch == '/' && i + 1 < text.size() && text[i + 1] == '/')) {
            std::size_t start = i;
            while (i < text.size() && text[i] != '\n') ++i;
            push_token(tokens, start, i, SyntaxTokenKind::Comment);
            continue;
        }
        if (!pythonLike && ch == '/' && i + 1 < text.size() && text[i + 1] == '*') {
            std::size_t start = i;
            i += 2;
            while (i + 1 < text.size() && !(text[i] == '*' && text[i + 1] == '/')) ++i;
            i = std::min(i + 2, text.size());
            push_token(tokens, start, i, SyntaxTokenKind::Comment);
            continue;
        }
        if ((language == "C" || language == "C++") && ch == '#') {
            std::size_t start = i;
            while (i < text.size() && text[i] != '\n') ++i;
            push_token(tokens, start, i, SyntaxTokenKind::Preprocessor);
            continue;
        }
        if (ch == '"' || ch == '\'' || ch == '`') {
            char quote = ch;
            std::size_t start = i++;
            bool escaping = false;
            while (i < text.size()) {
                if (escaping) {
                    escaping = false;
                } else if (text[i] == '\\') {
                    escaping = true;
                } else if (text[i] == quote) {
                    ++i;
                    break;
                } else if (text[i] == '\n' && quote != '`') {
                    break;
                }
                ++i;
            }
            push_token(tokens, start, i, SyntaxTokenKind::String);
            continue;
        }
        if (std::isdigit(static_cast<unsigned char>(ch))) {
            std::size_t start = i;
            while (i < text.size() && (std::isalnum(static_cast<unsigned char>(text[i])) || text[i] == '.' || text[i] == '_')) ++i;
            push_token(tokens, start, i, SyntaxTokenKind::Number);
            continue;
        }
        if (std::isalpha(static_cast<unsigned char>(ch)) || ch == '_') {
            std::size_t start = i;
            while (i < text.size() && word_char(text[i])) ++i;
            std::string word = text.substr(start, i - start);
            if (keywords.find(word) != keywords.end()) {
                push_token(tokens, start, i, SyntaxTokenKind::Keyword);
            }
            continue;
        }
        ++i;
    }
    return tokens;
}

}  // namespace fourideas::editor
