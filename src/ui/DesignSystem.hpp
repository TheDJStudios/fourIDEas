/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include <string>

namespace fourideas::ui {

struct Color {
    double red = 0.0;
    double green = 0.0;
    double blue = 0.0;
    double alpha = 1.0;
};

struct Theme {
    std::string id;
    std::string name;

    Color windowBackground;
    Color workbenchBackground;
    Color surfacePrimary;
    Color surfaceSecondary;
    Color surfaceElevated;
    Color editorBackground;
    Color sidebarBackground;
    Color panelBackground;
    Color titleBarBackground;
    Color statusBarBackground;
    Color inputBackground;
    Color hoverBackground;
    Color pressedBackground;
    Color selectedBackground;
    Color inactiveSelectedBackground;
    Color borderSubtle;
    Color borderNormal;
    Color borderStrong;
    Color textPrimary;
    Color textSecondary;
    Color textMuted;
    Color textDisabled;
    Color accent;
    Color accentHover;
    Color accentPressed;
    Color success;
    Color warning;
    Color error;
    Color info;
    Color focusRing;
    Color terminalBackground;
    Color terminalForeground;
    Color editorSelection;
    Color editorCurrentLine;
    Color editorLineNumber;
    Color editorLineNumberActive;
};

struct Typography {
    std::string uiFont = "Inter, SF Pro Text, Segoe UI, Ubuntu, system";
    std::string editorFont = "JetBrains Mono, Menlo, Consolas, monospace";
    std::string terminalFont = "JetBrains Mono, Menlo, Consolas, monospace";
    int title = 20;
    int section = 13;
    int body = 12;
    int caption = 11;
    int editor = 13;
    int terminal = 12;
};

struct Metrics {
    int space2 = 2;
    int space4 = 4;
    int space6 = 6;
    int space8 = 8;
    int space12 = 12;
    int space16 = 16;
    int space20 = 20;
    int space24 = 24;
    int radiusSmall = 4;
    int radiusMedium = 6;
    int radiusLarge = 8;
    int borderWidth = 1;
    int focusRingWidth = 2;
    int titleBarHeight = 44;
    int toolbarHeight = 48;
    int statusBarHeight = 24;
    int tabHeight = 30;
    int activityBarWidth = 52;
    int sidebarMinWidth = 280;
    int panelMinHeight = 180;
    int iconSize = 16;
    int controlHeight = 28;
};

struct DesignSystem {
    Theme theme;
    Typography typography;
    Metrics metrics;
};

enum class ComponentState {
    Normal,
    Hovered,
    Pressed,
    Selected,
    Disabled,
    Running,
    Success,
    Failed
};

DesignSystem make_design_system(const std::string& themeId);
Theme dark_theme();
Theme light_theme();
Color component_background(const Theme& theme, ComponentState state);
Color component_foreground(const Theme& theme, ComponentState state);
std::string icon_label(const std::string& iconId);

}  // namespace fourideas::ui
