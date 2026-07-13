#include "fourideas/native/NativeApp.hpp"

#include <filesystem>
#include <iostream>

int main(int argc, char** argv) {
    fourideas::native::NativeAppConfig config;
    config.title = "fourIDEas";

    if (argc > 1) {
        config.initialProject = std::filesystem::absolute(argv[1]);
    }

    try {
        return fourideas::native::run_native_app(argc, argv, config);
    } catch (const std::exception& error) {
        std::cerr << "fourIDEas failed to start: " << error.what() << '\n';
        return 1;
    }
}
