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

struct FileSearchResult {
    std::filesystem::path path;
    std::string displayPath;
    int score = 0;
};

struct TextSearchResult {
    std::filesystem::path path;
    int line = 0;
    int column = 0;
    std::string preview;
};

std::vector<FileSearchResult> fuzzy_find_files(const std::filesystem::path& projectRoot, const std::string& query, std::size_t limit = 80);
std::vector<TextSearchResult> search_text_in_project(
    const std::filesystem::path& projectRoot,
    const std::string& query,
    bool caseSensitive,
    bool wholeWord,
    bool regexMode,
    std::size_t limit = 500
);

}  // namespace fourideas::core
