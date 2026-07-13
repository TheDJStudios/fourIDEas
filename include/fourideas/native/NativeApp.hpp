#pragma once

#include <filesystem>
#include <string>

namespace fourideas::native {

struct NativeAppConfig {
    std::string title = "fourIDEas";
    int width = 1280;
    int height = 820;
    std::filesystem::path initialProject;
};

int run_native_app(int argc, char** argv, const NativeAppConfig& config);

}  // namespace fourideas::native
