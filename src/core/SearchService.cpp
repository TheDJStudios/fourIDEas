/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "SearchService.hpp"

#include "FileService.hpp"
#include "ProjectModel.hpp"

#include <algorithm>
#include <cctype>
#include <regex>
#include <sstream>

namespace fourideas::core {

namespace {

std::string lower_copy(std::string value) {
    std::transform(value.begin(), value.end(), value.begin(), [](unsigned char ch) {
        return static_cast<char>(std::tolower(ch));
    });
    return value;
}

int fuzzy_score(const std::string& haystack, const std::string& needle) {
    if (needle.empty()) {
        return 1;
    }
    std::string h = lower_copy(haystack);
    std::string n = lower_copy(needle);
    std::size_t pos = 0;
    int score = 0;
    for (char ch : n) {
        std::size_t found = h.find(ch, pos);
        if (found == std::string::npos) {
            return 0;
        }
        score += found == pos ? 8 : 2;
        pos = found + 1;
    }
    if (h.find(n) != std::string::npos) {
        score += 50;
    }
    return score;
}

bool is_binaryish(const std::filesystem::path& path) {
    static const std::vector<std::string> blocked = {
        ".png", ".jpg", ".jpeg", ".gif", ".pdf", ".zip", ".gz", ".dylib", ".so", ".dll", ".exe", ".o", ".a"
    };
    std::string extension = lower_copy(path.extension().string());
    return std::find(blocked.begin(), blocked.end(), extension) != blocked.end();
}

bool whole_word_at(const std::string& text, std::size_t pos, std::size_t length) {
    auto word = [](char ch) { return std::isalnum(static_cast<unsigned char>(ch)) || ch == '_'; };
    bool left = pos > 0 && word(text[pos - 1]);
    bool right = pos + length < text.size() && word(text[pos + length]);
    return !left && !right;
}

}  // namespace

std::vector<FileSearchResult> fuzzy_find_files(const std::filesystem::path& projectRoot, const std::string& query, std::size_t limit) {
    std::vector<FileSearchResult> results;
    FileNode root = load_project_tree(projectRoot);
    for (const FlatFileEntry& entry : flatten_project_tree(root)) {
        if (entry.directory) {
            continue;
        }
        std::string display = relative_display_path(projectRoot, entry.path);
        int score = fuzzy_score(display, query);
        if (score > 0) {
            results.push_back({entry.path, display, score});
        }
    }
    std::sort(results.begin(), results.end(), [](const auto& left, const auto& right) {
        if (left.score != right.score) {
            return left.score > right.score;
        }
        return left.displayPath < right.displayPath;
    });
    if (results.size() > limit) {
        results.resize(limit);
    }
    return results;
}

std::vector<TextSearchResult> search_text_in_project(
    const std::filesystem::path& projectRoot,
    const std::string& query,
    bool caseSensitive,
    bool wholeWord,
    bool regexMode,
    std::size_t limit
) {
    std::vector<TextSearchResult> results;
    if (query.empty()) {
        return results;
    }

    std::regex pattern;
    if (regexMode) {
        pattern = std::regex(query, caseSensitive ? std::regex::ECMAScript : std::regex::icase);
    }

    FileNode root = load_project_tree(projectRoot);
    for (const FlatFileEntry& entry : flatten_project_tree(root)) {
        if (entry.directory || is_binaryish(entry.path)) {
            continue;
        }

        std::string contents;
        try {
            contents = read_text_file(entry.path);
        } catch (...) {
            continue;
        }

        std::stringstream stream(contents);
        std::string line;
        int lineNo = 1;
        while (std::getline(stream, line)) {
            if (regexMode) {
                std::smatch match;
                if (std::regex_search(line, match, pattern)) {
                    results.push_back({entry.path, lineNo, static_cast<int>(match.position()) + 1, line});
                }
            } else {
                std::string haystack = caseSensitive ? line : lower_copy(line);
                std::string needle = caseSensitive ? query : lower_copy(query);
                std::size_t pos = haystack.find(needle);
                if (pos != std::string::npos && (!wholeWord || whole_word_at(line, pos, needle.size()))) {
                    results.push_back({entry.path, lineNo, static_cast<int>(pos) + 1, line});
                }
            }
            if (results.size() >= limit) {
                return results;
            }
            ++lineNo;
        }
    }
    return results;
}

}  // namespace fourideas::core
