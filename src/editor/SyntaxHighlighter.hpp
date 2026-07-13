/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include <filesystem>
#include <string>
#include <vector>

namespace fourideas::editor {

enum class SyntaxTokenKind {
    Keyword,
    String,
    Comment,
    Number,
    TypeName,
    Function,
    Preprocessor
};

struct SyntaxToken {
    std::size_t start = 0;
    std::size_t length = 0;
    SyntaxTokenKind kind = SyntaxTokenKind::Keyword;
};

std::string language_for_path(const std::filesystem::path& path);
std::vector<SyntaxToken> highlight_source(const std::string& text, const std::filesystem::path& path);

}  // namespace fourideas::editor
