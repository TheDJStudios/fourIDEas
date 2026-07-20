/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "app/CommandRegistry.hpp"
#include "core/Diagnostics.hpp"
#include "core/Settings.hpp"
#include "ui/DesignSystem.hpp"

#include <cassert>
#include <iostream>

int main() {
    fourideas::ui::DesignSystem dark = fourideas::ui::make_design_system("dark");
    assert(dark.theme.id == "fourideas-dark");
    assert(dark.metrics.activityBarWidth > 0);
    assert(!fourideas::ui::icon_label("folder").empty());

    fourideas::core::AppSettings settings;
    settings.theme = "light";
    settings.editor.fontSize = 15;
    std::string json = fourideas::core::settings_to_json(settings);
    assert(json.find("\"theme\": \"light\"") != std::string::npos);
    assert(json.find("\"fontSize\": 15") != std::string::npos);

    fourideas::app::CommandRegistry registry;
    bool ran = false;
    registry.register_command({"test.run", "Run Test", "Tests", "", true, [&]() { ran = true; }});
    assert(registry.run("test.run"));
    assert(ran);
    assert(!registry.run("missing"));

    std::string compilerOutput = "main.cpp:4:12: error: bad thing\n";
    std::vector<fourideas::core::Diagnostic> diagnostics = fourideas::core::parse_compiler_diagnostics(compilerOutput);
    assert(diagnostics.size() == 1);
    assert(diagnostics[0].line == 4);
    assert(diagnostics[0].column == 12);

    std::cout << "basic_tests passed\n";
    return 0;
}
