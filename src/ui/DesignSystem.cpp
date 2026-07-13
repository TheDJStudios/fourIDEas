/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "DesignSystem.hpp"

namespace fourideas::ui {

namespace {

Color rgb(int red, int green, int blue, double alpha = 1.0) {
    return {red / 255.0, green / 255.0, blue / 255.0, alpha};
}

}  // namespace

Theme dark_theme() {
    Theme theme;
    theme.id = "fourideas-dark";
    theme.name = "fourIDEas Dark";
    theme.windowBackground = rgb(20, 22, 26);
    theme.workbenchBackground = rgb(24, 26, 31);
    theme.surfacePrimary = rgb(29, 32, 38);
    theme.surfaceSecondary = rgb(35, 38, 45);
    theme.surfaceElevated = rgb(42, 46, 54);
    theme.editorBackground = rgb(21, 24, 29);
    theme.sidebarBackground = rgb(31, 34, 40);
    theme.panelBackground = rgb(18, 21, 26);
    theme.titleBarBackground = rgb(35, 38, 45);
    theme.statusBarBackground = rgb(39, 43, 51);
    theme.inputBackground = rgb(28, 31, 37);
    theme.hoverBackground = rgb(48, 54, 63);
    theme.pressedBackground = rgb(54, 61, 72);
    theme.selectedBackground = rgb(48, 67, 61);
    theme.inactiveSelectedBackground = rgb(42, 47, 55);
    theme.borderSubtle = rgb(44, 49, 58);
    theme.borderNormal = rgb(59, 65, 76);
    theme.borderStrong = rgb(82, 91, 106);
    theme.textPrimary = rgb(225, 230, 238);
    theme.textSecondary = rgb(174, 182, 194);
    theme.textMuted = rgb(132, 141, 155);
    theme.textDisabled = rgb(89, 96, 108);
    theme.accent = rgb(91, 184, 118);
    theme.accentHover = rgb(112, 206, 139);
    theme.accentPressed = rgb(63, 146, 89);
    theme.success = rgb(108, 210, 135);
    theme.warning = rgb(225, 174, 86);
    theme.error = rgb(232, 98, 87);
    theme.info = rgb(106, 160, 235);
    theme.focusRing = rgb(111, 205, 143);
    theme.terminalBackground = rgb(14, 17, 22);
    theme.terminalForeground = rgb(222, 229, 238);
    theme.editorSelection = rgb(49, 83, 104);
    theme.editorCurrentLine = rgb(27, 31, 37);
    theme.editorLineNumber = rgb(109, 119, 134);
    theme.editorLineNumberActive = rgb(190, 198, 210);
    return theme;
}

Theme light_theme() {
    Theme theme;
    theme.id = "fourideas-light";
    theme.name = "fourIDEas Light";
    theme.windowBackground = rgb(240, 242, 245);
    theme.workbenchBackground = rgb(247, 248, 250);
    theme.surfacePrimary = rgb(255, 255, 255);
    theme.surfaceSecondary = rgb(239, 242, 246);
    theme.surfaceElevated = rgb(255, 255, 255);
    theme.editorBackground = rgb(255, 255, 255);
    theme.sidebarBackground = rgb(241, 244, 248);
    theme.panelBackground = rgb(250, 251, 253);
    theme.titleBarBackground = rgb(235, 238, 243);
    theme.statusBarBackground = rgb(230, 234, 240);
    theme.inputBackground = rgb(255, 255, 255);
    theme.hoverBackground = rgb(226, 232, 239);
    theme.pressedBackground = rgb(216, 224, 233);
    theme.selectedBackground = rgb(211, 239, 220);
    theme.inactiveSelectedBackground = rgb(226, 231, 237);
    theme.borderSubtle = rgb(220, 225, 232);
    theme.borderNormal = rgb(202, 210, 220);
    theme.borderStrong = rgb(170, 181, 195);
    theme.textPrimary = rgb(28, 33, 40);
    theme.textSecondary = rgb(76, 85, 99);
    theme.textMuted = rgb(112, 122, 137);
    theme.textDisabled = rgb(160, 169, 181);
    theme.accent = rgb(50, 148, 82);
    theme.accentHover = rgb(40, 127, 69);
    theme.accentPressed = rgb(32, 104, 57);
    theme.success = rgb(50, 148, 82);
    theme.warning = rgb(177, 122, 38);
    theme.error = rgb(192, 67, 57);
    theme.info = rgb(51, 107, 190);
    theme.focusRing = rgb(50, 148, 82);
    theme.terminalBackground = rgb(20, 24, 30);
    theme.terminalForeground = rgb(231, 236, 244);
    theme.editorSelection = rgb(194, 224, 244);
    theme.editorCurrentLine = rgb(245, 247, 250);
    theme.editorLineNumber = rgb(126, 137, 152);
    theme.editorLineNumberActive = rgb(45, 54, 66);
    return theme;
}

DesignSystem make_design_system(const std::string& themeId) {
    DesignSystem system;
    system.theme = themeId == "light" || themeId == "fourideas-light" ? light_theme() : dark_theme();
    return system;
}

Color component_background(const Theme& theme, ComponentState state) {
    switch (state) {
        case ComponentState::Hovered: return theme.hoverBackground;
        case ComponentState::Pressed: return theme.pressedBackground;
        case ComponentState::Selected: return theme.selectedBackground;
        case ComponentState::Disabled: return theme.surfacePrimary;
        case ComponentState::Running: return theme.info;
        case ComponentState::Success: return theme.success;
        case ComponentState::Failed: return theme.error;
        case ComponentState::Normal: break;
    }
    return theme.surfaceSecondary;
}

Color component_foreground(const Theme& theme, ComponentState state) {
    if (state == ComponentState::Disabled) {
        return theme.textDisabled;
    }
    if (state == ComponentState::Running || state == ComponentState::Success || state == ComponentState::Failed) {
        return theme.windowBackground;
    }
    return theme.textPrimary;
}

std::string icon_label(const std::string& iconId) {
    if (iconId == "folder") return "EX";
    if (iconId == "magnifyingglass") return "SE";
    if (iconId == "point.3.connected.trianglepath.dotted") return "SC";
    if (iconId == "play.circle" || iconId == "play.fill") return "RN";
    if (iconId == "shippingbox") return "XT";
    if (iconId == "terminal") return "PY";
    if (iconId == "tray.full") return "PK";
    if (iconId == "network") return "RM";
    if (iconId == "gearshape") return "ST";
    if (iconId == "hammer") return "BD";
    if (iconId == "ladybug") return "DB";
    if (iconId == "stop.fill") return "SP";
    if (iconId == "command") return "CP";
    if (iconId == "sparkles") return "AI";
    if (iconId == "arrow.clockwise") return "RF";
    if (iconId == "rectangle.compress.vertical") return "CL";
    if (iconId == "eye") return "HD";
    if (iconId == "doc.badge.plus") return "NF";
    if (iconId == "folder.badge.plus") return "ND";
    return "??";
}

}  // namespace fourideas::ui
