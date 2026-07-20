/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "fourideas/native/NativeApp.hpp"

#include "app/CommandRegistry.hpp"
#include "core/AppPaths.hpp"
#include "core/Diagnostics.hpp"
#include "core/FileService.hpp"
#include "core/GitService.hpp"
#include "core/PackageManager.hpp"
#include "core/ProjectModel.hpp"
#include "core/PythonEnvironment.hpp"
#include "core/SearchService.hpp"
#include "core/Settings.hpp"
#include "core/Toolchain.hpp"
#include "editor/SyntaxHighlighter.hpp"
#include "run/RunConfiguration.hpp"
#include "terminal/TerminalSession.hpp"
#include "ui/DesignSystem.hpp"

#import <Cocoa/Cocoa.h>

#include <cfloat>
#include <filesystem>
#include <map>
#include <memory>
#include <set>
#include <string>
#include <thread>
#include <vector>

using fourideas::core::AppPaths;
using fourideas::core::AppSettings;
using fourideas::core::Diagnostic;
using fourideas::core::FlatFileEntry;
using fourideas::core::GitStatus;
using fourideas::core::PackageRepository;
using fourideas::core::ProjectTreeOptions;
using fourideas::core::ToolInfo;
using fourideas::core::ToolchainSnapshot;
using fourideas::ui::ComponentState;
using fourideas::ui::DesignSystem;

namespace {

constexpr CGFloat kActivityWidth = 52.0;
constexpr CGFloat kSidebarWidth = 310.0;
constexpr CGFloat kAssistantWidth = 320.0;
constexpr CGFloat kToolbarHeight = 48.0;
constexpr CGFloat kStatusHeight = 24.0;

NSString* ToNSString(const std::string& value) {
    return [NSString stringWithUTF8String:value.c_str()];
}

NSString* ToNSString(const char* value) {
    return [NSString stringWithUTF8String:value ? value : ""];
}

NSString* ToNSString(const std::filesystem::path& value) {
    return ToNSString(value.string());
}

std::string ToStdString(NSString* value) {
    if (!value) {
        return {};
    }
    const char* text = [value UTF8String];
    return text ? std::string(text) : std::string();
}

NSColor* Color(CGFloat r, CGFloat g, CGFloat b) {
    return [NSColor colorWithCalibratedRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:1.0];
}

NSColor* ToNSColor(const fourideas::ui::Color& color) {
    return [NSColor colorWithCalibratedRed:color.red green:color.green blue:color.blue alpha:color.alpha];
}

const DesignSystem& ActiveDesign() {
    static DesignSystem design = fourideas::ui::make_design_system("dark");
    return design;
}

NSColor* ThemeBackground() { return ToNSColor(ActiveDesign().theme.workbenchBackground); }
NSColor* ThemePanel() { return ToNSColor(ActiveDesign().theme.surfacePrimary); }
NSColor* ThemeEditor() { return ToNSColor(ActiveDesign().theme.editorBackground); }
NSColor* ThemeAccent() { return ToNSColor(ActiveDesign().theme.accent); }
NSColor* ThemeText() { return ToNSColor(ActiveDesign().theme.textPrimary); }
NSColor* ThemeSubtle() { return ToNSColor(ActiveDesign().theme.textSecondary); }

void SetBackground(NSView* view, NSColor* color) {
    view.wantsLayer = YES;
    view.layer.backgroundColor = color.CGColor;
}

NSTextField* Label(NSString* text, CGFloat size, NSFontWeight weight = NSFontWeightRegular, NSColor* color = ThemeText()) {
    NSTextField* label = [NSTextField labelWithString:text];
    label.font = [NSFont systemFontOfSize:size weight:weight];
    label.textColor = color;
    label.lineBreakMode = NSLineBreakByTruncatingMiddle;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    return label;
}

NSButton* Button(NSString* title, id target, SEL action) {
    NSButton* button = [NSButton buttonWithTitle:title target:target action:action];
    button.bezelStyle = NSBezelStyleRegularSquare;
    button.bordered = NO;
    button.wantsLayer = YES;
    button.layer.cornerRadius = ActiveDesign().metrics.radiusMedium;
    button.layer.borderWidth = ActiveDesign().metrics.borderWidth;
    button.layer.borderColor = ToNSColor(ActiveDesign().theme.borderSubtle).CGColor;
    button.layer.backgroundColor = ToNSColor(fourideas::ui::component_background(ActiveDesign().theme, ComponentState::Normal)).CGColor;
    button.contentTintColor = ThemeText();
    NSMutableAttributedString* titleString = [[NSMutableAttributedString alloc] initWithString:title];
    [titleString addAttribute:NSForegroundColorAttributeName value:ThemeText() range:NSMakeRange(0, title.length)];
    [titleString addAttribute:NSFontAttributeName value:[NSFont systemFontOfSize:12 weight:NSFontWeightMedium] range:NSMakeRange(0, title.length)];
    button.attributedTitle = titleString;
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button.heightAnchor constraintEqualToConstant:ActiveDesign().metrics.controlHeight].active = YES;
    return button;
}

NSButton* IconButton(NSString* symbol, NSString* fallback, id target, SEL action) {
    std::string label = fourideas::ui::icon_label(ToStdString(symbol));
    NSButton* button = [NSButton buttonWithTitle:ToNSString(label) target:target action:action];
    button.bezelStyle = NSBezelStyleRegularSquare;
    button.bordered = NO;
    button.wantsLayer = YES;
    button.layer.cornerRadius = ActiveDesign().metrics.radiusMedium;
    button.layer.borderWidth = ActiveDesign().metrics.borderWidth;
    button.layer.borderColor = ToNSColor(ActiveDesign().theme.borderSubtle).CGColor;
    button.layer.backgroundColor = ToNSColor(ActiveDesign().theme.surfaceSecondary).CGColor;
    button.contentTintColor = ThemeAccent();
    NSMutableAttributedString* titleString = [[NSMutableAttributedString alloc] initWithString:ToNSString(label)];
    [titleString addAttribute:NSForegroundColorAttributeName value:ThemeAccent() range:NSMakeRange(0, titleString.length)];
    [titleString addAttribute:NSFontAttributeName value:[NSFont monospacedSystemFontOfSize:10 weight:NSFontWeightSemibold] range:NSMakeRange(0, titleString.length)];
    button.attributedTitle = titleString;
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.toolTip = fallback;
    return button;
}

void ApplyButtonState(NSButton* button, ComponentState state) {
    if (!button) {
        return;
    }
    button.enabled = state != ComponentState::Disabled;
    button.wantsLayer = YES;
    button.layer.backgroundColor = ToNSColor(fourideas::ui::component_background(ActiveDesign().theme, state)).CGColor;
    button.layer.borderColor = ToNSColor(state == ComponentState::Selected ? ActiveDesign().theme.accent : ActiveDesign().theme.borderSubtle).CGColor;
    NSColor* foreground = ToNSColor(fourideas::ui::component_foreground(ActiveDesign().theme, state));
    NSString* title = button.title.length > 0 ? button.title : button.attributedTitle.string;
    NSMutableAttributedString* titleString = [[NSMutableAttributedString alloc] initWithString:title ? title : @""];
    [titleString addAttribute:NSForegroundColorAttributeName value:foreground range:NSMakeRange(0, titleString.length)];
    [titleString addAttribute:NSFontAttributeName value:[NSFont monospacedSystemFontOfSize:10 weight:NSFontWeightSemibold] range:NSMakeRange(0, titleString.length)];
    button.attributedTitle = titleString;
}

void StylePopup(NSPopUpButton* popup) {
    popup.bordered = NO;
    popup.wantsLayer = YES;
    popup.layer.cornerRadius = ActiveDesign().metrics.radiusMedium;
    popup.layer.borderWidth = ActiveDesign().metrics.borderWidth;
    popup.layer.borderColor = ToNSColor(ActiveDesign().theme.borderSubtle).CGColor;
    popup.layer.backgroundColor = ToNSColor(ActiveDesign().theme.inputBackground).CGColor;
    popup.contentTintColor = ThemeText();
}

void StyleTextField(NSTextField* field) {
    field.bordered = NO;
    field.wantsLayer = YES;
    field.layer.cornerRadius = ActiveDesign().metrics.radiusMedium;
    field.layer.borderWidth = ActiveDesign().metrics.borderWidth;
    field.layer.borderColor = ToNSColor(ActiveDesign().theme.borderSubtle).CGColor;
    field.layer.backgroundColor = ToNSColor(ActiveDesign().theme.inputBackground).CGColor;
    field.textColor = ThemeText();
    field.font = [NSFont systemFontOfSize:12 weight:NSFontWeightRegular];
}

NSStackView* Stack(NSArray<NSView*>* views, NSUserInterfaceLayoutOrientation orientation, CGFloat spacing) {
    NSStackView* stack = [[NSStackView alloc] init];
    stack.orientation = orientation;
    stack.alignment = orientation == NSUserInterfaceLayoutOrientationHorizontal ? NSLayoutAttributeCenterY : NSLayoutAttributeLeading;
    stack.spacing = spacing;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    for (NSView* view in views) {
        [stack addArrangedSubview:view];
    }
    return stack;
}

std::string basename_for_project(const std::filesystem::path& path) {
    if (path.empty()) {
        return "No Project";
    }
    std::string name = path.filename().string();
    return name.empty() ? path.string() : name;
}

std::string now_prefix() {
    NSDateFormatter* formatter = [[NSDateFormatter alloc] init];
    formatter.dateFormat = @"HH:mm:ss";
    return ToStdString([formatter stringFromDate:[NSDate date]]) + " ";
}

std::string strip_ansi_sequences(const std::string& input) {
    std::string output;
    for (std::size_t i = 0; i < input.size();) {
        if (input[i] == '\033' && i + 1 < input.size() && input[i + 1] == '[') {
            i += 2;
            while (i < input.size() && (input[i] < '@' || input[i] > '~')) {
                ++i;
            }
            if (i < input.size()) {
                ++i;
            }
            continue;
        }
        output.push_back(input[i]);
        ++i;
    }
    return output;
}

}  // namespace

@interface LineNumberRulerView : NSRulerView
- (instancetype)initWithTextView:(NSTextView*)textView;
@end

@implementation LineNumberRulerView {
    __weak NSTextView* _textView;
}

- (instancetype)initWithTextView:(NSTextView*)textView {
    self = [super initWithScrollView:textView.enclosingScrollView orientation:NSVerticalRuler];
    if (self) {
        _textView = textView;
        self.clientView = textView;
        self.ruleThickness = 48.0;
    }
    return self;
}

- (void)drawHashMarksAndLabelsInRect:(NSRect)rect {
    if (!_textView) {
        return;
    }
    [ThemeEditor() setFill];
    NSRectFill(rect);

    NSLayoutManager* layoutManager = _textView.layoutManager;
    NSTextContainer* textContainer = _textView.textContainer;
    NSRange visibleGlyphRange = [layoutManager glyphRangeForBoundingRect:_textView.enclosingScrollView.contentView.bounds
                                                          inTextContainer:textContainer];

    NSString* text = _textView.string ? _textView.string : @"";
    NSUInteger lineNumber = 1;
    for (NSUInteger i = 0; i < visibleGlyphRange.location && i < text.length; ++i) {
        if ([text characterAtIndex:i] == '\n') {
            ++lineNumber;
        }
    }

    NSUInteger glyphIndex = visibleGlyphRange.location;
    NSDictionary* attrs = @{
        NSFontAttributeName: [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightRegular],
        NSForegroundColorAttributeName: ThemeSubtle()
    };

    while (glyphIndex < NSMaxRange(visibleGlyphRange)) {
        NSRange lineRange;
        [layoutManager lineFragmentRectForGlyphAtIndex:glyphIndex effectiveRange:&lineRange];
        NSRect lineRect = [layoutManager lineFragmentRectForGlyphAtIndex:glyphIndex effectiveRange:NULL];
        CGFloat y = NSMinY(lineRect) - _textView.enclosingScrollView.contentView.bounds.origin.y + 2.0;
        NSString* number = [NSString stringWithFormat:@"%lu", static_cast<unsigned long>(lineNumber)];
        NSSize size = [number sizeWithAttributes:attrs];
        [number drawAtPoint:NSMakePoint(self.ruleThickness - size.width - 8.0, y) withAttributes:attrs];

        glyphIndex = NSMaxRange(lineRange);
        ++lineNumber;
        if (glyphIndex >= layoutManager.numberOfGlyphs) {
            break;
        }
    }
}

@end

struct EditorTabState {
    std::filesystem::path path;
    NSTabViewItem* item = nil;
    NSTextView* textView = nil;
    NSScrollView* scrollView = nil;
    bool dirty = false;
    bool pinned = false;
};

@interface FourIdeasController : NSWindowController <NSTableViewDataSource, NSTableViewDelegate, NSTextViewDelegate, NSTabViewDelegate>
@end

@implementation FourIdeasController {
    AppPaths _paths;
    AppSettings _settings;
    ToolchainSnapshot _tools;
    fourideas::app::CommandRegistry _commands;
    std::unique_ptr<fourideas::terminal::TerminalSession> _terminal;

    std::filesystem::path _projectRoot;
    ProjectTreeOptions _treeOptions;
    fourideas::core::FileNode _projectTree;
    std::set<std::filesystem::path> _collapsedFolders;
    std::vector<FlatFileEntry> _entries;
    std::vector<PackageRepository> _repositories;
    std::vector<Diagnostic> _diagnostics;
    GitStatus _gitStatus;

    NSView* _rootView;
    NSView* _toolbar;
    NSView* _activityBar;
    NSView* _sidebar;
    NSView* _workArea;
    NSView* _welcomeView;
    NSView* _editorContainer;
    NSView* _assistantPanel;
    NSLayoutConstraint* _assistantWidthConstraint;
    NSArray<NSLayoutConstraint*>* _assistantContentConstraints;
    NSView* _statusBar;
    NSTabView* _editorTabs;
    NSTabView* _bottomTabs;
    NSTableView* _projectTable;
    NSScrollView* _projectScroll;
    NSTableView* _searchResultsTable;
    NSTextView* _sidebarInfoView;
    NSScrollView* _sidebarInfoScroll;
    NSTextField* _projectLabel;
    NSTextField* _branchLabel;
    NSTextField* _statusLabel;
    NSTextField* _interpreterLabel;
    NSTextField* _cursorLabel;
    NSTextField* _diagnosticsLabel;
    NSTextField* _autosaveLabel;
    NSTextField* _sidebarTitle;
    NSTextField* _searchField;
    NSTextView* _terminalView;
    NSTextField* _terminalInput;
    NSTextView* _buildOutput;
    NSTextView* _runOutput;
    NSTextView* _outputView;
    NSTextView* _problemsView;
    NSTextView* _packagesOutput;
    NSTextView* _assistantTranscript;
    NSTextField* _assistantInput;
    NSPopUpButton* _buildConfigPopup;
    NSPopUpButton* _runConfigPopup;
    NSPopUpButton* _repositoryPopup;
    NSPopUpButton* _pythonPopup;
    NSTextField* _packageField;
    NSButton* _buildButton;
    NSButton* _runButton;
    NSButton* _debugButton;
    NSButton* _stopButton;
    NSMutableArray<NSButton*>* _activityButtons;
    NSTimer* _terminalTimer;

    std::vector<EditorTabState> _tabs;
    std::vector<fourideas::core::FileSearchResult> _fileSearchResults;
    std::vector<fourideas::core::TextSearchResult> _textSearchResults;
    std::string _activeLeftTool;
    bool _assistantVisible;
}

- (instancetype)initWithTitle:(NSString*)title width:(int)width height:(int)height project:(const std::filesystem::path&)project {
    NSWindow* window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, width, height)
                                                   styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                                                             NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
    window.title = title;
    window.minSize = NSMakeSize(1120, 720);
    window.titlebarAppearsTransparent = YES;

    self = [super initWithWindow:window];
    if (!self) {
        return nil;
    }

    _paths = fourideas::core::default_app_paths();
    fourideas::core::ensure_app_paths(_paths);
    _settings = fourideas::core::load_settings(_paths);
    _tools = fourideas::core::discover_developer_tools(_settings.customToolPaths);
    _treeOptions.showHiddenFiles = _settings.showHiddenFiles;
    _activeLeftTool = "explorer";
    _assistantVisible = false;

    [self buildInterface];
    [self registerCommands];
    [self refreshToolLabels];
    [self showWelcome];
    if (!project.empty()) {
        [self openProjectAt:project];
    }
    [self startTerminalIfNeeded];
    return self;
}

- (void)buildInterface {
    _rootView = self.window.contentView;
    SetBackground(_rootView, ThemeBackground());

    _toolbar = [[NSView alloc] init];
    SetBackground(_toolbar, ThemePanel());
    _toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    [_rootView addSubview:_toolbar];

    _activityBar = [[NSView alloc] init];
    SetBackground(_activityBar, Color(27, 29, 34));
    _activityBar.translatesAutoresizingMaskIntoConstraints = NO;
    [_rootView addSubview:_activityBar];

    _sidebar = [[NSView alloc] init];
    SetBackground(_sidebar, ThemePanel());
    _sidebar.translatesAutoresizingMaskIntoConstraints = NO;
    [_rootView addSubview:_sidebar];

    _workArea = [[NSView alloc] init];
    SetBackground(_workArea, ThemeBackground());
    _workArea.translatesAutoresizingMaskIntoConstraints = NO;
    [_rootView addSubview:_workArea];

    _assistantPanel = [[NSView alloc] init];
    SetBackground(_assistantPanel, ThemePanel());
    _assistantPanel.translatesAutoresizingMaskIntoConstraints = NO;
    [_rootView addSubview:_assistantPanel];

    _statusBar = [[NSView alloc] init];
    SetBackground(_statusBar, Color(34, 37, 43));
    _statusBar.translatesAutoresizingMaskIntoConstraints = NO;
    [_rootView addSubview:_statusBar];

    [NSLayoutConstraint activateConstraints:@[
        [_toolbar.leadingAnchor constraintEqualToAnchor:_rootView.leadingAnchor],
        [_toolbar.trailingAnchor constraintEqualToAnchor:_rootView.trailingAnchor],
        [_toolbar.topAnchor constraintEqualToAnchor:_rootView.topAnchor],
        [_toolbar.heightAnchor constraintEqualToConstant:kToolbarHeight],

        [_activityBar.leadingAnchor constraintEqualToAnchor:_rootView.leadingAnchor],
        [_activityBar.topAnchor constraintEqualToAnchor:_toolbar.bottomAnchor],
        [_activityBar.bottomAnchor constraintEqualToAnchor:_statusBar.topAnchor],
        [_activityBar.widthAnchor constraintEqualToConstant:kActivityWidth],

        [_sidebar.leadingAnchor constraintEqualToAnchor:_activityBar.trailingAnchor],
        [_sidebar.topAnchor constraintEqualToAnchor:_toolbar.bottomAnchor],
        [_sidebar.bottomAnchor constraintEqualToAnchor:_statusBar.topAnchor],
        [_sidebar.widthAnchor constraintEqualToConstant:kSidebarWidth],

        [_assistantPanel.trailingAnchor constraintEqualToAnchor:_rootView.trailingAnchor],
        [_assistantPanel.topAnchor constraintEqualToAnchor:_toolbar.bottomAnchor],
        [_assistantPanel.bottomAnchor constraintEqualToAnchor:_statusBar.topAnchor],
        (_assistantWidthConstraint = [_assistantPanel.widthAnchor constraintEqualToConstant:0]),

        [_workArea.leadingAnchor constraintEqualToAnchor:_sidebar.trailingAnchor],
        [_workArea.trailingAnchor constraintEqualToAnchor:_assistantPanel.leadingAnchor],
        [_workArea.topAnchor constraintEqualToAnchor:_toolbar.bottomAnchor],
        [_workArea.bottomAnchor constraintEqualToAnchor:_statusBar.topAnchor],

        [_statusBar.leadingAnchor constraintEqualToAnchor:_rootView.leadingAnchor],
        [_statusBar.trailingAnchor constraintEqualToAnchor:_rootView.trailingAnchor],
        [_statusBar.bottomAnchor constraintEqualToAnchor:_rootView.bottomAnchor],
        [_statusBar.heightAnchor constraintEqualToConstant:kStatusHeight]
    ]];

    [self buildToolbar];
    [self buildActivityBar];
    [self buildSidebar];
    [self buildWorkArea];
    [self buildAssistant];
    [self buildStatusBar];
    [self setAssistantVisible:false];
    [self refreshControlStates];
}

- (void)buildToolbar {
    _projectLabel = Label(@"No Project", 13, NSFontWeightSemibold);
    _branchLabel = Label(@"git: -", 12, NSFontWeightRegular, ThemeSubtle());

    _buildConfigPopup = [[NSPopUpButton alloc] init];
    [_buildConfigPopup addItemsWithTitles:@[@"Debug", @"Release", @"RelWithDebInfo"]];
    _buildConfigPopup.translatesAutoresizingMaskIntoConstraints = NO;
    StylePopup(_buildConfigPopup);

    _runConfigPopup = [[NSPopUpButton alloc] init];
    [_runConfigPopup addItemsWithTitles:@[@"Current File", @"Python Script", @"CMake Target", @"Shell Command"]];
    _runConfigPopup.translatesAutoresizingMaskIntoConstraints = NO;
    StylePopup(_runConfigPopup);

    _buildButton = IconButton(@"hammer", @"Build", self, @selector(buildProject:));
    _runButton = IconButton(@"play.fill", @"Run", self, @selector(runCurrentFile:));
    _debugButton = IconButton(@"ladybug", @"Debug", self, @selector(startDebugging:));
    _stopButton = IconButton(@"stop.fill", @"Stop", self, @selector(stopTasks:));
    NSButton* searchButton = IconButton(@"magnifyingglass", @"Search", self, @selector(showSearch:));
    NSButton* commandButton = IconButton(@"command", @"Command Palette", self, @selector(showCommandPalette:));
    NSButton* settingsButton = IconButton(@"gearshape", @"Settings", self, @selector(showSettings:));
    NSButton* aiButton = IconButton(@"sparkles", @"AI Assistant", self, @selector(toggleAssistant:));

    NSStackView* left = Stack(@[_projectLabel, _branchLabel], NSUserInterfaceLayoutOrientationHorizontal, 12);
    NSStackView* right = Stack(@[_buildConfigPopup, _runConfigPopup, _buildButton, _runButton, _debugButton, _stopButton, searchButton, commandButton, settingsButton, aiButton],
                               NSUserInterfaceLayoutOrientationHorizontal, 8);
    NSStackView* toolbarStack = Stack(@[left, right], NSUserInterfaceLayoutOrientationHorizontal, 18);
    toolbarStack.edgeInsets = NSEdgeInsetsMake(7, 12, 7, 12);
    [_toolbar addSubview:toolbarStack];
    [left setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];

    [NSLayoutConstraint activateConstraints:@[
        [toolbarStack.leadingAnchor constraintEqualToAnchor:_toolbar.leadingAnchor],
        [toolbarStack.trailingAnchor constraintEqualToAnchor:_toolbar.trailingAnchor],
        [toolbarStack.topAnchor constraintEqualToAnchor:_toolbar.topAnchor],
        [toolbarStack.bottomAnchor constraintEqualToAnchor:_toolbar.bottomAnchor],
        [_buildConfigPopup.widthAnchor constraintEqualToConstant:110],
        [_runConfigPopup.widthAnchor constraintEqualToConstant:150]
    ]];
}

- (void)buildActivityBar {
    NSArray* specs = @[
        @[@"folder", @"Explorer", @"explorer"],
        @[@"magnifyingglass", @"Search", @"search"],
        @[@"point.3.connected.trianglepath.dotted", @"Source Control", @"git"],
        @[@"play.circle", @"Run and Debug", @"run"],
        @[@"shippingbox", @"Extensions", @"extensions"],
        @[@"terminal", @"Python Environments", @"python"],
        @[@"tray.full", @"Packages", @"packages"],
        @[@"network", @"Remote Tools", @"remote"],
        @[@"gearshape", @"Settings", @"settings"]
    ];

    _activityButtons = [NSMutableArray array];
    NSMutableArray<NSView*>* buttons = [NSMutableArray array];
    for (NSArray* spec in specs) {
        NSButton* button = IconButton(spec[0], spec[1], self, @selector(activityButtonPressed:));
        button.identifier = spec[2];
        button.layer.borderWidth = 0;
        [button.widthAnchor constraintEqualToConstant:36].active = YES;
        [button.heightAnchor constraintEqualToConstant:32].active = YES;
        [_activityButtons addObject:button];
        [buttons addObject:button];
    }
    NSStackView* stack = Stack(buttons, NSUserInterfaceLayoutOrientationVertical, 8);
    stack.edgeInsets = NSEdgeInsetsMake(12, 8, 12, 8);
    [_activityBar addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:_activityBar.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:_activityBar.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:_activityBar.topAnchor]
    ]];
}

- (void)buildSidebar {
    _sidebarTitle = Label(@"Explorer", 12, NSFontWeightBold, ThemeSubtle());
    NSButton* refresh = IconButton(@"arrow.clockwise", @"Refresh", self, @selector(refreshProject:));
    NSButton* collapse = IconButton(@"rectangle.compress.vertical", @"Collapse All", self, @selector(collapseAll:));
    NSButton* hidden = IconButton(@"eye", @"Toggle Hidden Files", self, @selector(toggleHiddenFiles:));
    NSButton* newFile = IconButton(@"doc.badge.plus", @"New File", self, @selector(createFile:));
    NSButton* newFolder = IconButton(@"folder.badge.plus", @"New Folder", self, @selector(createFolder:));
    NSStackView* header = Stack(@[_sidebarTitle, refresh, collapse, hidden, newFile, newFolder], NSUserInterfaceLayoutOrientationHorizontal, 6);
    header.edgeInsets = NSEdgeInsetsMake(10, 10, 6, 8);
    [_sidebar addSubview:header];
    [_sidebarTitle setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];

    _projectTable = [[NSTableView alloc] init];
    _projectTable.headerView = nil;
    _projectTable.delegate = self;
    _projectTable.dataSource = self;
    _projectTable.rowHeight = 24;
    _projectTable.selectionHighlightStyle = NSTableViewSelectionHighlightStyleRegular;
    _projectTable.backgroundColor = ThemePanel();
    _projectTable.gridStyleMask = NSTableViewGridNone;
    _projectTable.intercellSpacing = NSMakeSize(0.0, 2.0);
    NSTableColumn* projectColumn = [[NSTableColumn alloc] initWithIdentifier:@"project"];
    projectColumn.width = kSidebarWidth;
    [_projectTable addTableColumn:projectColumn];
    _projectTable.menu = [self projectContextMenu];

    _projectScroll = [[NSScrollView alloc] init];
    _projectScroll.documentView = _projectTable;
    _projectScroll.hasVerticalScroller = YES;
    _projectScroll.borderType = NSNoBorder;
    _projectScroll.backgroundColor = ThemePanel();
    _projectScroll.translatesAutoresizingMaskIntoConstraints = NO;
    [_sidebar addSubview:_projectScroll];

    _sidebarInfoView = [self readonlyTextView];
    _sidebarInfoView.textContainerInset = NSMakeSize(12.0, 12.0);
    _sidebarInfoScroll = [[NSScrollView alloc] init];
    _sidebarInfoScroll.documentView = _sidebarInfoView;
    _sidebarInfoScroll.hasVerticalScroller = YES;
    _sidebarInfoScroll.translatesAutoresizingMaskIntoConstraints = NO;
    _sidebarInfoScroll.hidden = YES;
    [_sidebar addSubview:_sidebarInfoScroll];

    [NSLayoutConstraint activateConstraints:@[
        [header.leadingAnchor constraintEqualToAnchor:_sidebar.leadingAnchor],
        [header.trailingAnchor constraintEqualToAnchor:_sidebar.trailingAnchor],
        [header.topAnchor constraintEqualToAnchor:_sidebar.topAnchor],
        [_projectScroll.leadingAnchor constraintEqualToAnchor:_sidebar.leadingAnchor],
        [_projectScroll.trailingAnchor constraintEqualToAnchor:_sidebar.trailingAnchor],
        [_projectScroll.topAnchor constraintEqualToAnchor:header.bottomAnchor],
        [_projectScroll.bottomAnchor constraintEqualToAnchor:_sidebar.bottomAnchor],
        [_sidebarInfoScroll.leadingAnchor constraintEqualToAnchor:_sidebar.leadingAnchor],
        [_sidebarInfoScroll.trailingAnchor constraintEqualToAnchor:_sidebar.trailingAnchor],
        [_sidebarInfoScroll.topAnchor constraintEqualToAnchor:header.bottomAnchor],
        [_sidebarInfoScroll.bottomAnchor constraintEqualToAnchor:_sidebar.bottomAnchor]
    ]];
}

- (void)buildWorkArea {
    _editorContainer = [[NSView alloc] init];
    SetBackground(_editorContainer, ThemeEditor());
    _editorContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [_workArea addSubview:_editorContainer];

    _editorTabs = [[NSTabView alloc] init];
    _editorTabs.delegate = self;
    _editorTabs.translatesAutoresizingMaskIntoConstraints = NO;
    [_editorContainer addSubview:_editorTabs];

    _welcomeView = [self makeWelcomeView];
    [_editorContainer addSubview:_welcomeView];

    _bottomTabs = [[NSTabView alloc] init];
    _bottomTabs.translatesAutoresizingMaskIntoConstraints = NO;
    [_workArea addSubview:_bottomTabs];

    [self buildBottomTabs];

    [NSLayoutConstraint activateConstraints:@[
        [_editorContainer.leadingAnchor constraintEqualToAnchor:_workArea.leadingAnchor],
        [_editorContainer.trailingAnchor constraintEqualToAnchor:_workArea.trailingAnchor],
        [_editorContainer.topAnchor constraintEqualToAnchor:_workArea.topAnchor],
        [_editorContainer.bottomAnchor constraintEqualToAnchor:_bottomTabs.topAnchor],
        [_editorTabs.leadingAnchor constraintEqualToAnchor:_editorContainer.leadingAnchor],
        [_editorTabs.trailingAnchor constraintEqualToAnchor:_editorContainer.trailingAnchor],
        [_editorTabs.topAnchor constraintEqualToAnchor:_editorContainer.topAnchor],
        [_editorTabs.bottomAnchor constraintEqualToAnchor:_editorContainer.bottomAnchor],
        [_welcomeView.leadingAnchor constraintEqualToAnchor:_editorContainer.leadingAnchor],
        [_welcomeView.trailingAnchor constraintEqualToAnchor:_editorContainer.trailingAnchor],
        [_welcomeView.topAnchor constraintEqualToAnchor:_editorContainer.topAnchor],
        [_welcomeView.bottomAnchor constraintEqualToAnchor:_editorContainer.bottomAnchor],
        [_bottomTabs.leadingAnchor constraintEqualToAnchor:_workArea.leadingAnchor],
        [_bottomTabs.trailingAnchor constraintEqualToAnchor:_workArea.trailingAnchor],
        [_bottomTabs.bottomAnchor constraintEqualToAnchor:_workArea.bottomAnchor],
        [_bottomTabs.heightAnchor constraintEqualToConstant:_settings.bottomPanelHeight]
    ]];
}

- (NSView*)makeWelcomeView {
    NSView* view = [[NSView alloc] init];
    SetBackground(view, ThemeEditor());
    view.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField* title = Label(@"fourIDEas", 36, NSFontWeightBold, ThemeText());
    NSTextField* subtitle = Label(@"Project workspace for building, running, and shipping code", 15, NSFontWeightRegular, ThemeSubtle());
    NSButton* open = Button(@"Open Project", self, @selector(openProject:));
    NSButton* create = Button(@"Create Project", self, @selector(newProjectWizard:));
    NSButton* clone = Button(@"Clone Repository", self, @selector(cloneRepository:));
    NSButton* docs = Button(@"Documentation", self, @selector(openDocumentation:));
    NSButton* settings = Button(@"Settings", self, @selector(showSettings:));
    NSButton* shortcuts = Button(@"Keyboard Shortcuts", self, @selector(showKeyboardShortcuts:));
    NSTextField* recent = Label(@"Recent Projects will appear here after opening a project.", 12, NSFontWeightRegular, ThemeSubtle());

    NSArray* buttons = @[open, create, clone, docs, settings, shortcuts];
    for (NSButton* button in buttons) {
        [button.widthAnchor constraintEqualToConstant:190].active = YES;
    }

    NSStackView* actions = Stack(buttons, NSUserInterfaceLayoutOrientationVertical, 9);
    NSStackView* stack = Stack(@[title, subtitle, actions, recent], NSUserInterfaceLayoutOrientationVertical, 16);
    stack.alignment = NSLayoutAttributeCenterX;
    [view addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:view.centerYAnchor constant:-30]
    ]];
    return view;
}

- (void)buildBottomTabs {
    _terminalView = [self readonlyTextView];
    _terminalInput = [[NSTextField alloc] init];
    _terminalInput.placeholderString = @"Type a shell command and press Return";
    _terminalInput.target = self;
    _terminalInput.action = @selector(sendTerminalInput:);
    _terminalInput.translatesAutoresizingMaskIntoConstraints = NO;
    StyleTextField(_terminalInput);
    NSButton* newTerminal = Button(@"New", self, @selector(newTerminal:));
    NSButton* clearTerminal = Button(@"Clear", self, @selector(clearTerminal:));
    NSButton* restartTerminal = Button(@"Restart", self, @selector(restartTerminal:));
    NSButton* interruptTerminal = Button(@"Interrupt", self, @selector(interruptTerminal:));
    NSStackView* terminalToolbar = Stack(@[newTerminal, clearTerminal, restartTerminal, interruptTerminal, _terminalInput],
                                         NSUserInterfaceLayoutOrientationHorizontal, 8);
    [_terminalInput setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSView* terminalView = [self panelWithToolbar:terminalToolbar textView:_terminalView];
    [self addBottomTab:@"Terminal" view:terminalView];

    _buildOutput = [self readonlyTextView];
    [self addBottomTab:@"Build" view:[self outputPanelWithTextView:_buildOutput clearSelector:@selector(clearBuildOutput:)]];
    _runOutput = [self readonlyTextView];
    [self addBottomTab:@"Run" view:[self outputPanelWithTextView:_runOutput clearSelector:@selector(clearRunOutput:)]];
    [self addBottomTab:@"Debug Console" view:[self placeholderPanel:@"Debugger controls are wired through the Debug toolbar and ready for LLDB/GDB adapters."]];
    _problemsView = [self readonlyTextView];
    [self addBottomTab:@"Problems" view:[self outputPanelWithTextView:_problemsView clearSelector:@selector(clearProblems:)]];
    _outputView = [self readonlyTextView];
    [self addBottomTab:@"Output" view:[self outputPanelWithTextView:_outputView clearSelector:@selector(clearOutput:)]];
    [self addBottomTab:@"Packages" view:[self buildPackageView]];
    [self addBottomTab:@"Tests" view:[self placeholderPanel:@"Test adapters will contribute results here."]];
}

- (NSTextView*)readonlyTextView {
    NSTextView* textView = [[NSTextView alloc] init];
    textView.editable = NO;
    textView.font = [NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular];
    textView.textColor = ThemeText();
    textView.backgroundColor = Color(18, 20, 24);
    textView.insertionPointColor = NSColor.whiteColor;
    return textView;
}

- (void)addBottomTab:(NSString*)label view:(NSView*)view {
    NSTabViewItem* item = [[NSTabViewItem alloc] initWithIdentifier:label];
    item.label = label;
    item.view = view;
    [_bottomTabs addTabViewItem:item];
}

- (NSView*)panelWithToolbar:(NSView*)toolbar textView:(NSTextView*)textView {
    NSView* view = [[NSView alloc] init];
    SetBackground(view, Color(18, 20, 24));
    toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    NSScrollView* scroll = [[NSScrollView alloc] init];
    scroll.documentView = textView;
    scroll.hasVerticalScroller = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [view addSubview:toolbar];
    [view addSubview:scroll];
    [NSLayoutConstraint activateConstraints:@[
        [toolbar.leadingAnchor constraintEqualToAnchor:view.leadingAnchor constant:8],
        [toolbar.trailingAnchor constraintEqualToAnchor:view.trailingAnchor constant:-8],
        [toolbar.topAnchor constraintEqualToAnchor:view.topAnchor constant:6],
        [scroll.leadingAnchor constraintEqualToAnchor:view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:view.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:toolbar.bottomAnchor constant:6],
        [scroll.bottomAnchor constraintEqualToAnchor:view.bottomAnchor]
    ]];
    return view;
}

- (NSView*)outputPanelWithTextView:(NSTextView*)textView clearSelector:(SEL)selector {
    NSButton* clear = Button(@"Clear", self, selector);
    NSButton* copy = Button(@"Copy", self, @selector(copyActiveOutput:));
    NSButton* timestamps = Button(@"Timestamps", self, @selector(toggleTimestamps:));
    NSButton* filter = Button(@"Filter", self, @selector(filterOutput:));
    NSStackView* toolbar = Stack(@[clear, copy, timestamps, filter], NSUserInterfaceLayoutOrientationHorizontal, 8);
    return [self panelWithToolbar:toolbar textView:textView];
}

- (NSView*)placeholderPanel:(NSString*)text {
    NSView* view = [[NSView alloc] init];
    SetBackground(view, Color(18, 20, 24));
    NSTextField* label = Label(text, 12, NSFontWeightRegular, ThemeSubtle());
    [view addSubview:label];
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:view.leadingAnchor constant:16],
        [label.topAnchor constraintEqualToAnchor:view.topAnchor constant:16]
    ]];
    return view;
}

- (NSView*)buildPackageView {
    NSView* view = [[NSView alloc] init];
    SetBackground(view, Color(18, 20, 24));

    _pythonPopup = [[NSPopUpButton alloc] init];
    _pythonPopup.translatesAutoresizingMaskIntoConstraints = NO;
    StylePopup(_pythonPopup);
    _repositoryPopup = [[NSPopUpButton alloc] init];
    _repositoryPopup.translatesAutoresizingMaskIntoConstraints = NO;
    StylePopup(_repositoryPopup);
    _packageField = [[NSTextField alloc] init];
    _packageField.placeholderString = @"package name";
    _packageField.translatesAutoresizingMaskIntoConstraints = NO;
    StyleTextField(_packageField);
    NSButton* install = Button(@"Install", self, @selector(installPackage:));
    NSButton* uninstall = Button(@"Uninstall", self, @selector(uninstallPackage:));
    NSButton* upgrade = Button(@"Upgrade", self, @selector(upgradePackage:));
    NSButton* details = Button(@"Details", self, @selector(showPackageDetails:));
    NSButton* refresh = Button(@"Refresh", self, @selector(listInstalledPackages:));
    NSButton* createVenv = Button(@"Create .venv", self, @selector(createVirtualEnvironment:));
    NSButton* importVenv = Button(@"Import Venv", self, @selector(importVirtualEnvironment:));
    NSButton* templateButton = Button(@"Add Plugin Template", self, @selector(addPluginTemplate:));
    _packagesOutput = [self readonlyTextView];

    NSStackView* controls = Stack(@[Label(@"Python", 12, NSFontWeightRegular, ThemeSubtle()), _pythonPopup,
                                   Label(@"Repo", 12, NSFontWeightRegular, ThemeSubtle()), _repositoryPopup,
                                   _packageField, install, uninstall, upgrade, details, refresh, createVenv, importVenv, templateButton],
                                  NSUserInterfaceLayoutOrientationHorizontal, 8);
    [_packageField.widthAnchor constraintGreaterThanOrEqualToConstant:150].active = YES;
    [_pythonPopup.widthAnchor constraintGreaterThanOrEqualToConstant:190].active = YES;
    [_repositoryPopup.widthAnchor constraintGreaterThanOrEqualToConstant:130].active = YES;

    NSScrollView* scroll = [[NSScrollView alloc] init];
    scroll.documentView = _packagesOutput;
    scroll.hasVerticalScroller = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [view addSubview:controls];
    [view addSubview:scroll];
    [NSLayoutConstraint activateConstraints:@[
        [controls.leadingAnchor constraintEqualToAnchor:view.leadingAnchor constant:10],
        [controls.trailingAnchor constraintLessThanOrEqualToAnchor:view.trailingAnchor constant:-10],
        [controls.topAnchor constraintEqualToAnchor:view.topAnchor constant:8],
        [scroll.leadingAnchor constraintEqualToAnchor:view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:view.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:controls.bottomAnchor constant:8],
        [scroll.bottomAnchor constraintEqualToAnchor:view.bottomAnchor]
    ]];
    return view;
}

- (void)buildAssistant {
    NSTextField* title = Label(@"AI Assistant", 13, NSFontWeightBold, ThemeText());
    NSButton* newChat = Button(@"New Chat", self, @selector(newAIChat:));
    NSButton* addFile = Button(@"Add Current File", self, @selector(addCurrentFileToAI:));
    NSButton* provider = Button(@"Provider Settings", self, @selector(showAIProviderSettings:));
    _assistantTranscript = [self readonlyTextView];
    _assistantTranscript.string = @"AI providers are optional. Configure an OpenAI-compatible, Ollama, or custom HTTP provider in Settings.\n";
    _assistantInput = [[NSTextField alloc] init];
    _assistantInput.placeholderString = @"Ask about this project...";
    _assistantInput.translatesAutoresizingMaskIntoConstraints = NO;
    StyleTextField(_assistantInput);
    NSButton* send = Button(@"Send", self, @selector(sendAIMessage:));
    NSStackView* header = Stack(@[title, newChat], NSUserInterfaceLayoutOrientationHorizontal, 8);
    NSStackView* tools = Stack(@[addFile, provider], NSUserInterfaceLayoutOrientationHorizontal, 8);
    NSStackView* input = Stack(@[_assistantInput, send], NSUserInterfaceLayoutOrientationHorizontal, 8);
    [_assistantInput setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSScrollView* scroll = [[NSScrollView alloc] init];
    scroll.documentView = _assistantTranscript;
    scroll.hasVerticalScroller = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;

    [_assistantPanel addSubview:header];
    [_assistantPanel addSubview:tools];
    [_assistantPanel addSubview:scroll];
    [_assistantPanel addSubview:input];
    _assistantContentConstraints = @[
        [header.leadingAnchor constraintEqualToAnchor:_assistantPanel.leadingAnchor constant:12],
        [header.trailingAnchor constraintEqualToAnchor:_assistantPanel.trailingAnchor constant:-12],
        [header.topAnchor constraintEqualToAnchor:_assistantPanel.topAnchor constant:10],
        [tools.leadingAnchor constraintEqualToAnchor:_assistantPanel.leadingAnchor constant:12],
        [tools.trailingAnchor constraintLessThanOrEqualToAnchor:_assistantPanel.trailingAnchor constant:-12],
        [tools.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:10],
        [scroll.leadingAnchor constraintEqualToAnchor:_assistantPanel.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:_assistantPanel.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:tools.bottomAnchor constant:10],
        [scroll.bottomAnchor constraintEqualToAnchor:input.topAnchor constant:-10],
        [input.leadingAnchor constraintEqualToAnchor:_assistantPanel.leadingAnchor constant:10],
        [input.trailingAnchor constraintEqualToAnchor:_assistantPanel.trailingAnchor constant:-10],
        [input.bottomAnchor constraintEqualToAnchor:_assistantPanel.bottomAnchor constant:-10]
    ];
    [NSLayoutConstraint activateConstraints:_assistantContentConstraints];
}

- (void)buildStatusBar {
    _statusLabel = Label(@"Ready", 11, NSFontWeightRegular, ThemeSubtle());
    _interpreterLabel = Label(@"Python: -", 11, NSFontWeightRegular, ThemeSubtle());
    _cursorLabel = Label(@"Ln 1, Col 1", 11, NSFontWeightRegular, ThemeSubtle());
    _diagnosticsLabel = Label(@"0 problems", 11, NSFontWeightRegular, ThemeSubtle());
    _autosaveLabel = Label(@"Autosave: on", 11, NSFontWeightRegular, Color(126, 211, 134));
    NSTextField* encoding = Label(@"UTF-8  LF  Spaces: 4", 11, NSFontWeightRegular, ThemeSubtle());
    NSStackView* stack = Stack(@[_statusLabel, _autosaveLabel, _interpreterLabel, _cursorLabel, encoding, _diagnosticsLabel],
                               NSUserInterfaceLayoutOrientationHorizontal, 14);
    stack.edgeInsets = NSEdgeInsetsMake(3, 10, 3, 10);
    [_statusBar addSubview:stack];
    [_statusLabel setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:_statusBar.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:_statusBar.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:_statusBar.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:_statusBar.bottomAnchor]
    ]];
}

- (void)setAssistantVisible:(bool)visible {
    _assistantVisible = visible;
    _assistantPanel.hidden = !visible;
    _assistantWidthConstraint.constant = visible ? kAssistantWidth : 0.0;

    for (NSView* subview in _assistantPanel.subviews) {
        subview.hidden = !visible;
    }

    if (_assistantContentConstraints) {
        if (visible) {
            [NSLayoutConstraint activateConstraints:_assistantContentConstraints];
        } else {
            [NSLayoutConstraint deactivateConstraints:_assistantContentConstraints];
        }
    }

    [_rootView layoutSubtreeIfNeeded];
}

- (NSMenu*)projectContextMenu {
    NSMenu* menu = [[NSMenu alloc] initWithTitle:@"Project"];
    [menu addItemWithTitle:@"New File" action:@selector(createFile:) keyEquivalent:@""];
    [menu addItemWithTitle:@"New Folder" action:@selector(createFolder:) keyEquivalent:@""];
    [menu addItem:[NSMenuItem separatorItem]];
    [menu addItemWithTitle:@"Rename" action:@selector(renameSelectedPath:) keyEquivalent:@""];
    [menu addItemWithTitle:@"Duplicate" action:@selector(duplicateSelectedPath:) keyEquivalent:@""];
    [menu addItemWithTitle:@"Delete" action:@selector(deleteSelectedPath:) keyEquivalent:@""];
    [menu addItem:[NSMenuItem separatorItem]];
    [menu addItemWithTitle:@"Copy Path" action:@selector(copySelectedPath:) keyEquivalent:@""];
    [menu addItemWithTitle:@"Reveal in Finder" action:@selector(revealSelectedPath:) keyEquivalent:@""];
    [menu addItemWithTitle:@"Open in Terminal" action:@selector(openSelectedPathInTerminal:) keyEquivalent:@""];
    [menu addItem:[NSMenuItem separatorItem]];
    [menu addItemWithTitle:@"Refresh" action:@selector(refreshProject:) keyEquivalent:@""];
    [menu addItemWithTitle:@"Collapse All" action:@selector(collapseAll:) keyEquivalent:@""];
    return menu;
}

- (void)registerCommands {
    auto add = [&](std::string id, std::string title, SEL selector, std::string shortcut = "") {
        FourIdeasController* controller = self;
        _commands.register_command({id, title, "General", shortcut, true, [controller, selector]() {
            [controller performSelectorOnMainThread:selector withObject:nil waitUntilDone:NO];
        }});
    };
    add("project.open", "Open Project", @selector(openProject:), "Command+O");
    add("file.new", "New File", @selector(createFile:), "Command+N");
    add("file.save", "Save", @selector(saveCurrentFile:), "Command+S");
    add("file.saveAll", "Save All", @selector(saveAll:), "Command+Option+S");
    add("build.project", "Build Project", @selector(buildProject:), "Command+B");
    add("run.current", "Run Current File", @selector(runCurrentFile:), "Command+R");
    add("debug.start", "Start Debugging", @selector(startDebugging:), "Command+Shift+D");
    add("search.quickOpen", "Quick Open", @selector(showQuickOpen:), "Command+P");
    add("search.project", "Search Project", @selector(showSearch:), "Command+Shift+F");
    add("terminal.toggle", "Toggle Terminal", @selector(toggleTerminal:), "Control+`");
    add("settings.open", "Settings", @selector(showSettings:), "Command+,");
}

- (void)refreshToolLabels {
    NSString* project = ToNSString(basename_for_project(_projectRoot));
    _projectLabel.stringValue = project;
    _branchLabel.stringValue = _gitStatus.repository ? ToNSString("git: " + _gitStatus.branch) : @"git: -";
    [self refreshControlStates];
}

- (void)refreshControlStates {
    bool hasProject = !_projectRoot.empty();
    bool hasActiveFile = [self activeTab] != nullptr;
    ToolInfo cmake = [self toolNamed:"cmake"];
    ToolInfo lldb = [self toolNamed:"lldb"];
    ToolInfo gdb = [self toolNamed:"gdb"];
    bool canBuild = hasProject && cmake.found && std::filesystem::exists(_projectRoot / "CMakeLists.txt");
    bool canDebug = hasActiveFile && (lldb.found || gdb.found);

    ApplyButtonState(_buildButton, canBuild ? ComponentState::Normal : ComponentState::Disabled);
    ApplyButtonState(_runButton, hasActiveFile ? ComponentState::Normal : ComponentState::Disabled);
    ApplyButtonState(_debugButton, canDebug ? ComponentState::Normal : ComponentState::Disabled);
    ApplyButtonState(_stopButton, _terminal && _terminal->running() ? ComponentState::Normal : ComponentState::Disabled);

    _buildButton.toolTip = canBuild ? @"Build Project (Command+B)" : @"Build disabled: open a CMake project and install CMake.";
    _runButton.toolTip = hasActiveFile ? @"Run Current File (Command+R)" : @"Run disabled: open a file first.";
    _debugButton.toolTip = canDebug ? @"Debug (Command+Shift+D)" : @"Debug disabled: debugger backend is not configured for the active file.";
    _stopButton.toolTip = @"Interrupt active terminal or process.";

    for (NSButton* button in _activityButtons) {
        bool selected = [button.identifier isEqualToString:ToNSString(_activeLeftTool)];
        ApplyButtonState(button, selected ? ComponentState::Selected : ComponentState::Normal);
    }
}

- (ToolInfo)toolNamed:(const std::string&)name {
    for (const ToolInfo& tool : _tools.tools) {
        if (tool.name == name) {
            return tool;
        }
    }
    return fourideas::core::discover_executable(name, _settings.customToolPaths);
}

- (void)showWelcome {
    _welcomeView.hidden = NO;
    _editorTabs.hidden = YES;
}

- (void)hideWelcome {
    _welcomeView.hidden = YES;
    _editorTabs.hidden = NO;
}

- (void)openProjectAt:(const std::filesystem::path&)path {
    try {
        if (path.empty() || !std::filesystem::exists(path) || !std::filesystem::is_directory(path)) {
            [self appendOutput:"Open Project failed: path is not a directory.\n"];
            return;
        }
        _projectRoot = std::filesystem::absolute(path);
        if (_projectRoot == std::filesystem::path("/") || _projectRoot.root_path() == _projectRoot) {
            [self appendOutput:"Refusing to open a filesystem root as a project.\n"];
            return;
        }
        fourideas::core::ensure_project_layout(_projectRoot);
        fourideas::run::ProjectConfiguration config = fourideas::run::load_project_configuration(_projectRoot);
        fourideas::run::save_project_configuration(_projectRoot, config);
        [self refreshProject:nil];
        [self refreshGitStatus];
        [self refreshPythonEnvironments];
        [self refreshRepositories:nil];
        if (_terminal) {
            _terminal->stop();
            _terminal.reset();
            _terminalView.string = @"";
        }
        [self startTerminalIfNeeded];
        [self hideWelcome];
        [self appendOutput:"Opened project: " + _projectRoot.string() + "\n"];
        [self refreshToolLabels];
        [self refreshControlStates];
    } catch (const std::exception& error) {
        [self showError:ToNSString(error.what())];
    }
}

- (void)refreshProject:(id)sender {
    if (_projectRoot.empty()) {
        return;
    }
    _projectTree = fourideas::core::load_project_tree(_projectRoot, _treeOptions);
    _entries = fourideas::core::flatten_project_tree(_projectTree, _collapsedFolders);
    [_projectTable reloadData];
}

- (void)refreshGitStatus {
    if (_projectRoot.empty()) {
        return;
    }
    ToolInfo git = [self toolNamed:"git"];
    if (!git.found) {
        _gitStatus = {};
        _gitStatus.error = git.setupHint;
        return;
    }
    _gitStatus = fourideas::core::read_git_status(_projectRoot, git.path);
    [self refreshToolLabels];
}

- (void)refreshPythonEnvironments {
    [_pythonPopup removeAllItems];
    if (_projectRoot.empty()) {
        [_pythonPopup addItemWithTitle:@"No project"];
        return;
    }
    std::vector<fourideas::core::PythonEnvironment> environments = fourideas::core::discover_python_environments(_projectRoot);
    if (environments.empty()) {
        [_pythonPopup addItemWithTitle:@"No Python found"];
        _interpreterLabel.stringValue = @"Python: missing";
        return;
    }
    for (const auto& environment : environments) {
        [_pythonPopup addItemWithTitle:ToNSString(environment.displayName)];
    }
    _interpreterLabel.stringValue = ToNSString("Python: " + environments.front().displayName);
}

- (NSInteger)numberOfRowsInTableView:(NSTableView*)tableView {
    if (tableView == _projectTable) return static_cast<NSInteger>(_entries.size());
    if (tableView == _searchResultsTable) return static_cast<NSInteger>(_fileSearchResults.size());
    return 0;
}

- (NSView*)tableView:(NSTableView*)tableView viewForTableColumn:(NSTableColumn*)tableColumn row:(NSInteger)row {
    NSTextField* cell = [tableView makeViewWithIdentifier:@"Cell" owner:self];
    if (!cell) {
        cell = [[NSTextField alloc] init];
        cell.identifier = @"Cell";
        cell.bezeled = NO;
        cell.drawsBackground = NO;
        cell.editable = NO;
        cell.selectable = NO;
        cell.font = [NSFont systemFontOfSize:12];
    }

    if (tableView == _projectTable && row >= 0 && row < static_cast<NSInteger>(_entries.size())) {
        const FlatFileEntry& entry = _entries[static_cast<std::size_t>(row)];
        std::string prefix(static_cast<std::size_t>(entry.depth) * 2, ' ');
        std::string icon = entry.directory ? (_collapsedFolders.count(entry.path) ? "▸ " : "▾ ") : "  ";
        std::string gitMark;
        for (const auto& file : _gitStatus.files) {
            if ((_projectRoot / file.path) == entry.path) {
                gitMark = "  " + file.status;
                break;
            }
        }
        cell.stringValue = ToNSString(prefix + icon + entry.path.filename().string() + gitMark);
        cell.textColor = entry.directory ? ThemeText() : ThemeSubtle();
    } else if (tableView == _searchResultsTable && row >= 0 && row < static_cast<NSInteger>(_fileSearchResults.size())) {
        cell.stringValue = ToNSString(_fileSearchResults[static_cast<std::size_t>(row)].displayPath);
        cell.textColor = ThemeText();
    }
    return cell;
}

- (void)tableViewSelectionDidChange:(NSNotification*)notification {
    NSTableView* table = notification.object;
    if (table == _projectTable) {
        NSInteger row = _projectTable.selectedRow;
        if (row < 0 || row >= static_cast<NSInteger>(_entries.size())) return;
        const FlatFileEntry& entry = _entries[static_cast<std::size_t>(row)];
        if (entry.directory) {
            if (_collapsedFolders.count(entry.path)) {
                _collapsedFolders.erase(entry.path);
            } else {
                _collapsedFolders.insert(entry.path);
            }
            [self refreshProject:nil];
            return;
        }
        [self openFile:entry.path preview:false line:0 column:0];
    } else if (table == _searchResultsTable) {
        NSInteger row = _searchResultsTable.selectedRow;
        if (row >= 0 && row < static_cast<NSInteger>(_fileSearchResults.size())) {
            [self openFile:_fileSearchResults[static_cast<std::size_t>(row)].path preview:false line:0 column:0];
        }
    }
}

- (EditorTabState*)activeTab {
    NSTabViewItem* selected = _editorTabs.selectedTabViewItem;
    if (!selected) return nullptr;
    for (EditorTabState& tab : _tabs) {
        if (tab.item == selected) {
            return &tab;
        }
    }
    return nullptr;
}

- (EditorTabState*)tabForPath:(const std::filesystem::path&)path {
    for (EditorTabState& tab : _tabs) {
        if (tab.path == path) {
            return &tab;
        }
    }
    return nullptr;
}

- (void)openFile:(const std::filesystem::path&)path preview:(bool)preview line:(int)line column:(int)column {
    try {
        if (std::filesystem::file_size(path) > 5 * 1024 * 1024) {
            [self appendOutput:"Large file safeguard: refusing to open files over 5 MB for now.\n"];
            return;
        }
        [self hideWelcome];
        if (EditorTabState* existing = [self tabForPath:path]) {
            [_editorTabs selectTabViewItem:existing->item];
            [self updateStatusForTab:existing];
            return;
        }

        EditorTabState tab;
        tab.path = path;
        tab.item = [[NSTabViewItem alloc] initWithIdentifier:ToNSString(path.string())];
        tab.item.label = ToNSString(path.filename().string());
        tab.scrollView = [NSTextView scrollableTextView];
        tab.scrollView.hasVerticalScroller = YES;
        tab.scrollView.hasHorizontalScroller = NO;
        tab.scrollView.borderType = NSNoBorder;
        tab.textView = (NSTextView*)tab.scrollView.documentView;
        tab.textView.delegate = self;
        NSFont* configuredFont = [NSFont fontWithName:ToNSString(_settings.editor.fontFamily) size:_settings.editor.fontSize];
        tab.textView.font = configuredFont ? configuredFont : [NSFont monospacedSystemFontOfSize:_settings.editor.fontSize weight:NSFontWeightRegular];
        tab.textView.automaticQuoteSubstitutionEnabled = NO;
        tab.textView.automaticDashSubstitutionEnabled = NO;
        tab.textView.automaticTextReplacementEnabled = NO;
        tab.textView.backgroundColor = ThemeEditor();
        tab.textView.textColor = ThemeText();
        tab.textView.insertionPointColor = NSColor.whiteColor;
        std::string fileContents = fourideas::core::read_text_file(path);
        tab.textView.string = ToNSString(fileContents);
        [self configureEditorTextView:tab.textView inScrollView:tab.scrollView];
        tab.scrollView.hasVerticalRuler = NO;
        tab.scrollView.rulersVisible = NO;
        tab.scrollView.verticalRulerView = nil;
        tab.item.view = tab.scrollView;
        [_editorTabs addTabViewItem:tab.item];
        _tabs.push_back(tab);
        [_editorTabs selectTabViewItem:tab.item];
        [self applySyntaxToTextView:tab.textView path:path];
        [self appendOutput:"Opened " + fourideas::core::relative_display_path(_projectRoot, path) +
                           " (" + std::to_string(fileContents.size()) + " bytes)\n"];
        [self updateStatusForTab:&_tabs.back()];
        [self refreshControlStates];
    } catch (const std::exception& error) {
        [self showError:ToNSString(error.what())];
    }
}

- (void)configureEditorTextView:(NSTextView*)textView inScrollView:(NSScrollView*)scrollView {
    const CGFloat initialWidth = 1200.0;
    const CGFloat initialHeight = 20000.0;
    textView.minSize = NSMakeSize(0.0, 0.0);
    textView.maxSize = NSMakeSize(FLT_MAX, FLT_MAX);
    textView.verticallyResizable = YES;
    textView.horizontallyResizable = NO;
    textView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    textView.frame = NSMakeRect(0.0, 0.0, initialWidth, initialHeight);
    textView.textContainer.containerSize = NSMakeSize(initialWidth, FLT_MAX);
    textView.textContainer.widthTracksTextView = YES;
    textView.textContainerInset = NSMakeSize(12.0, 10.0);
    textView.drawsBackground = YES;
    textView.editable = YES;
    textView.selectable = YES;
    textView.richText = YES;
    textView.importsGraphics = NO;
    textView.allowsUndo = YES;
    textView.usesFindPanel = YES;
}

- (void)applyPlainEditorStyle:(NSTextView*)textView {
    NSFont* font = textView.font ? textView.font : [NSFont monospacedSystemFontOfSize:_settings.editor.fontSize weight:NSFontWeightRegular];
    NSDictionary* attributes = @{
        NSForegroundColorAttributeName: ThemeText(),
        NSBackgroundColorAttributeName: ThemeEditor(),
        NSFontAttributeName: font
    };
    NSRange full = NSMakeRange(0, textView.string.length);
    if (full.length > 0) {
        [textView.textStorage addAttributes:attributes range:full];
    }
    textView.typingAttributes = attributes;
    textView.font = font;
    textView.textColor = ThemeText();
    textView.backgroundColor = ThemeEditor();
    [textView.layoutManager ensureLayoutForTextContainer:textView.textContainer];
    [textView setNeedsDisplay:YES];
}

- (void)applySyntaxToTextView:(NSTextView*)textView path:(const std::filesystem::path&)path {
    NSString* text = textView.string ? textView.string : @"";
    NSRange selectedRange = textView.selectedRange;
    NSRange full = NSMakeRange(0, text.length);
    NSFont* font = textView.font ? textView.font : [NSFont monospacedSystemFontOfSize:_settings.editor.fontSize weight:NSFontWeightRegular];

    [textView.textStorage beginEditing];
    if (full.length > 0) {
        [textView.textStorage addAttributes:@{
            NSForegroundColorAttributeName: ThemeText(),
            NSFontAttributeName: font
        } range:full];
    }

    std::vector<fourideas::editor::SyntaxToken> tokens = fourideas::editor::highlight_source(ToStdString(text), path);
    for (const auto& token : tokens) {
        if (token.start + token.length > text.length) continue;
        NSColor* color = ThemeAccent();
        switch (token.kind) {
            case fourideas::editor::SyntaxTokenKind::Keyword: color = Color(199, 146, 234); break;
            case fourideas::editor::SyntaxTokenKind::String: color = Color(195, 232, 141); break;
            case fourideas::editor::SyntaxTokenKind::Comment: color = Color(105, 112, 125); break;
            case fourideas::editor::SyntaxTokenKind::Number: color = Color(247, 140, 108); break;
            case fourideas::editor::SyntaxTokenKind::Preprocessor: color = Color(130, 170, 255); break;
            default: color = ThemeAccent(); break;
        }
        [textView.textStorage addAttribute:NSForegroundColorAttributeName value:color range:NSMakeRange(token.start, token.length)];
    }
    [textView.textStorage endEditing];
    textView.textColor = ThemeText();
    textView.backgroundColor = ThemeEditor();
    textView.typingAttributes = @{
        NSForegroundColorAttributeName: ThemeText(),
        NSFontAttributeName: font
    };
    if (selectedRange.location <= textView.string.length) {
        textView.selectedRange = selectedRange;
    }
    [textView.layoutManager ensureLayoutForTextContainer:textView.textContainer];
    [textView setNeedsDisplay:YES];
}

- (void)textDidChange:(NSNotification*)notification {
    NSTextView* textView = notification.object;
    for (EditorTabState& tab : _tabs) {
        if (tab.textView == textView) {
            try {
                fourideas::core::atomic_write_text_file(tab.path, ToStdString(textView.string));
                tab.dirty = false;
                tab.item.label = ToNSString(tab.path.filename().string());
                _autosaveLabel.stringValue = @"Autosaved";
                _autosaveLabel.textColor = Color(126, 211, 134);
                [self applySyntaxToTextView:textView path:tab.path];
            } catch (const std::exception& error) {
                tab.dirty = true;
                tab.item.label = ToNSString("● " + tab.path.filename().string());
                _autosaveLabel.stringValue = @"Autosave failed";
                _autosaveLabel.textColor = Color(255, 112, 102);
                [self appendOutput:"Autosave failed for " + tab.path.string() + ": " + error.what() + "\n"];
            }
            if (tab.scrollView.verticalRulerView) {
                [tab.scrollView.verticalRulerView setNeedsDisplay:YES];
            }
            [self updateCursorStatus:textView];
            break;
        }
    }
}

- (BOOL)textView:(NSTextView*)textView shouldChangeTextInRange:(NSRange)affectedCharRange replacementString:(NSString*)replacementString {
    if (![replacementString isEqualToString:@"\n"]) {
        return YES;
    }

    NSString* text = textView.string ? textView.string : @"";
    if (affectedCharRange.location > text.length) {
        return YES;
    }

    NSRange lineRange = [text lineRangeForRange:NSMakeRange(affectedCharRange.location, 0)];
    NSString* line = [text substringWithRange:NSMakeRange(lineRange.location, affectedCharRange.location - lineRange.location)];
    NSMutableString* indent = [NSMutableString string];
    for (NSUInteger i = 0; i < line.length; ++i) {
        unichar ch = [line characterAtIndex:i];
        if (ch == ' ' || ch == '\t') {
            [indent appendFormat:@"%C", ch];
        } else {
            break;
        }
    }

    NSString* trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if ([trimmed hasSuffix:@":"] || [trimmed hasSuffix:@"{"] || [trimmed hasSuffix:@"["] || [trimmed hasSuffix:@"("]) {
        if (_settings.editor.insertSpaces) {
            [indent appendString:[@"" stringByPaddingToLength:static_cast<NSUInteger>(_settings.editor.tabWidth) withString:@" " startingAtIndex:0]];
        } else {
            [indent appendString:@"\t"];
        }
    }

    NSString* insertion = [@"\n" stringByAppendingString:indent];
    [textView insertText:insertion replacementRange:affectedCharRange];
    return NO;
}

- (void)textViewDidChangeSelection:(NSNotification*)notification {
    [self updateCursorStatus:notification.object];
}

- (void)updateCursorStatus:(NSTextView*)textView {
    NSUInteger location = textView.selectedRange.location;
    NSString* text = textView.string ? textView.string : @"";
    NSUInteger line = 1;
    NSUInteger column = 1;
    for (NSUInteger i = 0; i < location && i < text.length; ++i) {
        if ([text characterAtIndex:i] == '\n') {
            ++line;
            column = 1;
        } else {
            ++column;
        }
    }
    _cursorLabel.stringValue = [NSString stringWithFormat:@"Ln %lu, Col %lu", static_cast<unsigned long>(line), static_cast<unsigned long>(column)];
}

- (void)updateStatusForTab:(EditorTabState*)tab {
    if (!tab) return;
    _statusLabel.stringValue = ToNSString(fourideas::core::relative_display_path(_projectRoot, tab->path) + "  ·  " +
                                          fourideas::editor::language_for_path(tab->path));
    [self updateCursorStatus:tab->textView];
}

- (void)saveCurrentFile:(id)sender {
    EditorTabState* tab = [self activeTab];
    if (!tab) {
        [self appendOutput:"No active file to save.\n"];
        return;
    }
    try {
        fourideas::core::atomic_write_text_file(tab->path, ToStdString(tab->textView.string));
        tab->dirty = false;
        tab->item.label = ToNSString(tab->path.filename().string());
        [self applySyntaxToTextView:tab->textView path:tab->path];
        [self appendOutput:"Saved " + fourideas::core::relative_display_path(_projectRoot, tab->path) + "\n"];
    } catch (const std::exception& error) {
        [self showError:ToNSString(error.what())];
    }
}

- (void)saveAll:(id)sender {
    for (EditorTabState& tab : _tabs) {
        if (!tab.dirty) continue;
        fourideas::core::atomic_write_text_file(tab.path, ToStdString(tab.textView.string));
        tab.dirty = false;
        tab.item.label = ToNSString(tab.path.filename().string());
    }
    [self appendOutput:"Saved all modified files.\n"];
}

- (void)runCurrentFile:(id)sender {
    EditorTabState* tab = [self activeTab];
    if (!tab) {
        [self appendRun:"No active file to run.\n"];
        return;
    }
    [self saveCurrentFile:nil];
    if (tab->path.extension() != ".py") {
        [self appendRun:"Current-file run currently supports Python files. Use run configurations for executables and shell commands.\n"];
        return;
    }
    fourideas::core::PythonEnvironment environment = fourideas::core::discover_python_environment(_projectRoot);
    std::filesystem::path file = tab->path;
    [self appendRun:"$ " + environment.pythonExecutable + " " + file.string() + "\n"];
    FourIdeasController* controller = self;
    std::thread([controller, environment, file]() {
        fourideas::core::ProcessResult result = fourideas::core::run_python_file(environment, file);
        [controller appendRunOnMain:result.output + "\n(exit " + std::to_string(result.exitCode) + ")\n"];
    }).detach();
}

- (void)buildProject:(id)sender {
    if (_projectRoot.empty()) {
        [self appendBuild:"No project is open.\n"];
        return;
    }
    ToolInfo cmake = [self toolNamed:"cmake"];
    if (!cmake.found) {
        [self appendBuild:"CMake is missing. " + cmake.setupHint + "\n"];
        return;
    }
    if (!std::filesystem::exists(_projectRoot / "CMakeLists.txt")) {
        [self appendBuild:"No CMakeLists.txt found. Generic build/run configurations are available from the run selector.\n"];
        return;
    }
    std::string config = ToStdString(_buildConfigPopup.titleOfSelectedItem);
    std::filesystem::path buildDir = _projectRoot / "build" / (config == "Release" ? "release" : "debug");
    std::filesystem::create_directories(buildDir);
    std::filesystem::path projectRoot = _projectRoot;
    std::filesystem::path cmakePath = cmake.path;
    [self appendBuild:"Configuring CMake in " + buildDir.string() + "\n"];
    ApplyButtonState(_buildButton, ComponentState::Running);
    FourIdeasController* controller = self;
    std::thread([controller, projectRoot, cmakePath, buildDir, config]() {
        fourideas::core::ProcessResult configure = fourideas::core::run_command_in_directory(
            fourideas::core::shell_quote(cmakePath) + " -S " + fourideas::core::shell_quote(projectRoot) +
                " -B " + fourideas::core::shell_quote(buildDir) + " -DCMAKE_BUILD_TYPE=" + config,
            projectRoot);
        [controller appendBuildOnMain:configure.output];
        if (configure.exitCode != 0) {
            std::string output = configure.output;
            dispatch_async(dispatch_get_main_queue(), ^{
                [controller updateDiagnosticsFromOutput:output];
                ApplyButtonState(controller->_buildButton, ComponentState::Failed);
            });
            return;
        }
        [controller appendBuildOnMain:"Building...\n"];
        fourideas::core::ProcessResult build = fourideas::core::run_command_in_directory(
            fourideas::core::shell_quote(cmakePath) + " --build " + fourideas::core::shell_quote(buildDir),
            projectRoot);
        [controller appendBuildOnMain:build.output + "\n(exit " + std::to_string(build.exitCode) + ")\n"];
        std::string output = build.output;
        int exitCode = build.exitCode;
        dispatch_async(dispatch_get_main_queue(), ^{
            [controller updateDiagnosticsFromOutput:output];
            ApplyButtonState(controller->_buildButton, exitCode == 0 ? ComponentState::Success : ComponentState::Failed);
        });
    }).detach();
}

- (void)updateDiagnosticsFromOutput:(const std::string&)output {
    _diagnostics = fourideas::core::parse_compiler_diagnostics(output);
    std::string problems;
    for (const Diagnostic& diagnostic : _diagnostics) {
        problems += fourideas::core::diagnostic_severity_label(diagnostic.severity) + " " +
                    diagnostic.file.string() + ":" + std::to_string(diagnostic.line) + ":" +
                    std::to_string(diagnostic.column) + " " + diagnostic.message + "\n";
    }
    _problemsView.string = ToNSString(problems.empty() ? "No problems detected.\n" : problems);
    _diagnosticsLabel.stringValue = ToNSString(std::to_string(_diagnostics.size()) + " problems");
}

- (void)startTerminalIfNeeded {
    if (_terminal && _terminal->running()) {
        return;
    }
    _terminal = fourideas::terminal::create_terminal_session();
    std::filesystem::path cwd = _projectRoot.empty() ? std::filesystem::current_path() : _projectRoot;
    std::string shell = fourideas::terminal::default_user_shell();
    if (_terminal->start(cwd, shell)) {
        [self appendTerminal:"Started terminal: " + shell + "\n"];
    } else {
        [self appendTerminal:"Terminal PTY could not start on this platform.\n"];
    }
    _terminalTimer = [NSTimer scheduledTimerWithTimeInterval:0.15 target:self selector:@selector(pollTerminal:) userInfo:nil repeats:YES];
}

- (void)pollTerminal:(id)sender {
    if (!_terminal) return;
    std::string output = _terminal->read_available();
    if (!output.empty()) {
        [self appendTerminal:output];
    }
}

- (void)sendTerminalInput:(id)sender {
    [self startTerminalIfNeeded];
    std::string input = ToStdString(_terminalInput.stringValue);
    if (input.empty()) return;
    _terminal->write(input + "\n");
    _terminalInput.stringValue = @"";
}

- (void)appendText:(NSTextView*)textView text:(const std::string&)text {
    NSString* existing = textView.string ? textView.string : @"";
    textView.string = [existing stringByAppendingString:ToNSString(text)];
    [textView scrollRangeToVisible:NSMakeRange(textView.string.length, 0)];
}

- (void)appendOutput:(const std::string&)text { [self appendText:_outputView text:now_prefix() + text]; }
- (void)appendBuild:(const std::string&)text { [self appendText:_buildOutput text:now_prefix() + text]; }
- (void)appendRun:(const std::string&)text { [self appendText:_runOutput text:now_prefix() + text]; }
- (void)appendTerminal:(const std::string&)text { [self appendText:_terminalView text:strip_ansi_sequences(text)]; }
- (void)appendPackages:(const std::string&)text { [self appendText:_packagesOutput text:now_prefix() + text]; }

- (void)appendOutputOnMain:(const std::string&)text {
    std::string copy = text;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self appendOutput:copy];
    });
}

- (void)appendBuildOnMain:(const std::string&)text {
    std::string copy = text;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self appendBuild:copy];
    });
}

- (void)appendRunOnMain:(const std::string&)text {
    std::string copy = text;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self appendRun:copy];
    });
}

- (void)appendPackagesOnMain:(const std::string&)text {
    std::string copy = text;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self appendPackages:copy];
    });
}

- (void)activityButtonPressed:(id)sender {
    NSButton* button = sender;
    _activeLeftTool = ToStdString(button.identifier);
    [self switchLeftTool:_activeLeftTool];
    [self refreshControlStates];
}

- (void)showProjectExplorerSidebar {
    _projectScroll.hidden = NO;
    _sidebarInfoScroll.hidden = YES;
}

- (void)showSidebarInfoWithTitle:(NSString*)title body:(const std::string&)body {
    _sidebarTitle.stringValue = title;
    _projectScroll.hidden = YES;
    _sidebarInfoScroll.hidden = NO;
    _sidebarInfoView.string = ToNSString(body);
}

- (std::string)pythonSidebarBody {
    std::string body = "Python Environments\n\n";
    if (_projectRoot.empty()) {
        return body + "Open a project first.\n";
    }
    body += "Project: " + _projectRoot.string() + "\n\n";
    body += "Detected interpreters:\n";
    std::vector<fourideas::core::PythonEnvironment> environments = fourideas::core::discover_python_environments(_projectRoot);
    if (environments.empty()) {
        body += "- None found. Install Python 3 or configure a custom interpreter later.\n";
    } else {
        for (const auto& environment : environments) {
            body += "- " + environment.displayName + "\n";
        }
    }
    body += "\nHow to set up a project venv:\n";
    body += "1. Click the Packages tab below.\n";
    body += "2. Click Create .venv.\n";
    body += "3. fourIDEas will detect .venv/bin/python automatically.\n\n";
    body += "To use an existing venv, click Import Venv in the Packages tab and choose the venv folder or Python executable.\n\n";
    body += "A venv is for running Python and installing packages. Syntax highlighting does not need a venv.\n";
    return body;
}

- (std::string)gitSidebarBody {
    [self refreshGitStatus];
    if (!_gitStatus.repository) {
        return "Source Control\n\nThis project is not a Git repository, or Git is missing.\n\n" + _gitStatus.error + "\n";
    }
    std::string body = "Source Control\n\nBranch: " + _gitStatus.branch + "\nRoot: " + _gitStatus.root.string() + "\n\nChanges:\n";
    if (_gitStatus.files.empty()) {
        body += "- Working tree clean\n";
    } else {
        for (const auto& file : _gitStatus.files) {
            body += "- " + file.status + "  " + file.path.string() + "\n";
        }
    }
    return body;
}

- (void)switchLeftTool:(const std::string&)tool {
    if (tool == "explorer") {
        _sidebarTitle.stringValue = @"Explorer";
        [self showProjectExplorerSidebar];
    } else if (tool == "search") {
        [self showSidebarInfoWithTitle:@"Search" body:"Search\n\nUse Command+P for quick open.\nUse Command+Shift+F for project search.\n\nOpening search now...\n"];
        [self showSearch:nil];
    } else if (tool == "git") {
        [self showSidebarInfoWithTitle:@"Source Control" body:[self gitSidebarBody]];
    } else if (tool == "run") {
        [self showSidebarInfoWithTitle:@"Run and Debug" body:"Run and Debug\n\nRun Current File uses the selected Python interpreter for .py files.\nBuild uses CMake when CMakeLists.txt exists.\nDebugger UI is present; LLDB/GDB backend is next.\n\nUse Command+R to run, Command+B to build.\n"];
        [_bottomTabs selectTabViewItemWithIdentifier:@"Run"];
    } else if (tool == "packages") {
        [self showSidebarInfoWithTitle:@"Packages" body:"Packages\n\nUse the Packages tab below to install, uninstall, upgrade, list, and inspect Python packages.\nCreate .venv is available there too.\n"];
        [_bottomTabs selectTabViewItemWithIdentifier:@"Packages"];
    } else if (tool == "python") {
        [self showSidebarInfoWithTitle:@"Python" body:[self pythonSidebarBody]];
        [_bottomTabs selectTabViewItemWithIdentifier:@"Packages"];
    } else if (tool == "extensions") {
        [self showSidebarInfoWithTitle:@"Extensions" body:"Extensions\n\nDeclarative extension manifests are documented in docs/extensions.md.\nExtension execution is intentionally disabled until the security model is implemented.\n"];
    } else if (tool == "remote") {
        [self showSidebarInfoWithTitle:@"Remote Tools" body:"Remote Tools\n\nRemote project and SSH backends are not enabled yet. This panel is reserved for the platform abstraction.\n"];
    } else if (tool == "settings") {
        [self showSidebarInfoWithTitle:@"Settings" body:"Settings\n\nApplication settings are persisted in the platform app support directory.\nOpen the Settings dialog for the current storage path and editor defaults.\n"];
        [self showSettings:nil];
    } else {
        [self showSidebarInfoWithTitle:ToNSString(tool) body:"This tool window has a registered sidebar surface.\n"];
    }
}

- (void)showSearch:(id)sender {
    NSAlert* alert = [[NSAlert alloc] init];
    alert.messageText = @"Search in Project";
    alert.informativeText = @"Enter text to search across project files.";
    [alert addButtonWithTitle:@"Search"];
    [alert addButtonWithTitle:@"Cancel"];
    NSTextField* input = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 420, 24)];
    input.placeholderString = @"search text";
    alert.accessoryView = input;
    if ([alert runModal] == NSAlertFirstButtonReturn) {
        _textSearchResults = fourideas::core::search_text_in_project(_projectRoot, ToStdString(input.stringValue), false, false, false);
        std::string output;
        for (const auto& result : _textSearchResults) {
            output += fourideas::core::relative_display_path(_projectRoot, result.path) + ":" +
                      std::to_string(result.line) + ":" + std::to_string(result.column) + " " + result.preview + "\n";
        }
        [self appendOutput:output.empty() ? "No matches.\n" : output];
    }
}

- (void)showQuickOpen:(id)sender {
    NSAlert* alert = [[NSAlert alloc] init];
    alert.messageText = @"Quick Open";
    alert.informativeText = @"Type a fuzzy file name. The best match opens.";
    [alert addButtonWithTitle:@"Open"];
    [alert addButtonWithTitle:@"Cancel"];
    NSTextField* input = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 420, 24)];
    input.placeholderString = @"main py";
    alert.accessoryView = input;
    if ([alert runModal] == NSAlertFirstButtonReturn) {
        auto results = fourideas::core::fuzzy_find_files(_projectRoot, ToStdString(input.stringValue), 1);
        if (!results.empty()) {
            [self openFile:results.front().path preview:false line:0 column:0];
        }
    }
}

- (void)showCommandPalette:(id)sender {
    NSAlert* alert = [[NSAlert alloc] init];
    alert.messageText = @"Command Palette";
    alert.informativeText = @"Type part of a command name. The first match runs.";
    [alert addButtonWithTitle:@"Run"];
    [alert addButtonWithTitle:@"Cancel"];
    NSTextField* input = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 420, 24)];
    input.placeholderString = @"save all";
    alert.accessoryView = input;
    if ([alert runModal] == NSAlertFirstButtonReturn) {
        std::string query = ToStdString(input.stringValue);
        std::transform(query.begin(), query.end(), query.begin(), ::tolower);
        for (const auto& command : _commands.commands()) {
            std::string title = command.title;
            std::transform(title.begin(), title.end(), title.begin(), ::tolower);
            if (title.find(query) != std::string::npos) {
                _commands.run(command.id);
                return;
            }
        }
        [self appendOutput:"No command matched: " + query + "\n"];
    }
}

- (void)createFile:(id)sender {
    NSString* value = [self prompt:@"New File" info:@"Path relative to the current project." placeholder:@"src/main.py"];
    if (!value || value.length == 0 || _projectRoot.empty()) return;
    try {
        std::filesystem::path path = fourideas::core::create_file(_projectRoot, ToStdString(value));
        [self refreshProject:nil];
        [self openFile:path preview:false line:0 column:0];
    } catch (const std::exception& error) {
        [self showError:ToNSString(error.what())];
    }
}

- (void)createFolder:(id)sender {
    NSString* value = [self prompt:@"New Folder" info:@"Path relative to the current project." placeholder:@"src"];
    if (!value || value.length == 0 || _projectRoot.empty()) return;
    try {
        fourideas::core::create_folder(_projectRoot, ToStdString(value));
        [self refreshProject:nil];
    } catch (const std::exception& error) {
        [self showError:ToNSString(error.what())];
    }
}

- (NSString*)prompt:(NSString*)title info:(NSString*)info placeholder:(NSString*)placeholder {
    NSAlert* alert = [[NSAlert alloc] init];
    alert.messageText = title;
    alert.informativeText = info;
    [alert addButtonWithTitle:@"OK"];
    [alert addButtonWithTitle:@"Cancel"];
    NSTextField* input = [[NSTextField alloc] initWithFrame:NSMakeRect(0, 0, 380, 24)];
    input.placeholderString = placeholder;
    alert.accessoryView = input;
    return [alert runModal] == NSAlertFirstButtonReturn ? input.stringValue : nil;
}

- (std::filesystem::path)selectedProjectPath {
    NSInteger row = _projectTable.clickedRow >= 0 ? _projectTable.clickedRow : _projectTable.selectedRow;
    if (row < 0 || row >= static_cast<NSInteger>(_entries.size())) return {};
    return _entries[static_cast<std::size_t>(row)].path;
}

- (void)renameSelectedPath:(id)sender {
    std::filesystem::path path = [self selectedProjectPath];
    if (path.empty()) return;
    NSString* name = [self prompt:@"Rename" info:@"Enter the new file or folder name." placeholder:ToNSString(path.filename().string())];
    if (!name || name.length == 0) return;
    try {
        fourideas::core::rename_path(_projectRoot, path, ToStdString(name));
        [self refreshProject:nil];
    } catch (const std::exception& error) {
        [self showError:ToNSString(error.what())];
    }
}

- (void)duplicateSelectedPath:(id)sender {
    try {
        fourideas::core::duplicate_path(_projectRoot, [self selectedProjectPath]);
        [self refreshProject:nil];
    } catch (const std::exception& error) {
        [self showError:ToNSString(error.what())];
    }
}

- (void)deleteSelectedPath:(id)sender {
    std::filesystem::path path = [self selectedProjectPath];
    if (path.empty()) return;
    NSAlert* alert = [[NSAlert alloc] init];
    alert.messageText = @"Delete";
    alert.informativeText = ToNSString("Delete " + path.filename().string() + "? This cannot be undone.");
    [alert addButtonWithTitle:@"Delete"];
    [alert addButtonWithTitle:@"Cancel"];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;
    try {
        fourideas::core::delete_path(_projectRoot, path);
        [self refreshProject:nil];
    } catch (const std::exception& error) {
        [self showError:ToNSString(error.what())];
    }
}

- (void)copySelectedPath:(id)sender {
    std::filesystem::path path = [self selectedProjectPath];
    if (path.empty()) return;
    [[NSPasteboard generalPasteboard] clearContents];
    [[NSPasteboard generalPasteboard] setString:ToNSString(path) forType:NSPasteboardTypeString];
}

- (void)revealSelectedPath:(id)sender {
    std::filesystem::path path = [self selectedProjectPath];
    if (!path.empty()) {
        [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[[NSURL fileURLWithPath:ToNSString(path)]]];
    }
}

- (void)openSelectedPathInTerminal:(id)sender {
    std::filesystem::path path = [self selectedProjectPath];
    if (path.empty()) return;
    std::filesystem::path dir = std::filesystem::is_directory(path) ? path : path.parent_path();
    [self appendTerminal:"cd " + fourideas::core::shell_quote(dir) + "\n"];
    [self startTerminalIfNeeded];
    _terminal->write("cd " + fourideas::core::shell_quote(dir) + "\n");
    [_bottomTabs selectTabViewItemWithIdentifier:@"Terminal"];
}

- (void)collapseAll:(id)sender {
    _collapsedFolders.clear();
    for (const FlatFileEntry& entry : _entries) {
        if (entry.directory) {
            _collapsedFolders.insert(entry.path);
        }
    }
    [self refreshProject:nil];
}

- (void)toggleHiddenFiles:(id)sender {
    _settings.showHiddenFiles = !_settings.showHiddenFiles;
    _treeOptions.showHiddenFiles = _settings.showHiddenFiles;
    fourideas::core::save_settings(_paths, _settings);
    [self refreshProject:nil];
}

- (void)openProject:(id)sender {
    NSOpenPanel* panel = [NSOpenPanel openPanel];
    panel.canChooseDirectories = YES;
    panel.canChooseFiles = NO;
    panel.allowsMultipleSelection = NO;
    panel.prompt = @"Open Project";
    if ([panel runModal] == NSModalResponseOK) {
        [self openProjectAt:std::filesystem::path(ToStdString(panel.URL.path))];
    }
}

- (void)newProjectWizard:(id)sender {
    NSString* name = [self prompt:@"New Project" info:@"Enter a project name. It will be created in the selected folder." placeholder:@"MyProject"];
    if (!name || name.length == 0) return;
    NSOpenPanel* panel = [NSOpenPanel openPanel];
    panel.canChooseDirectories = YES;
    panel.canChooseFiles = NO;
    panel.prompt = @"Choose Location";
    if ([panel runModal] != NSModalResponseOK) return;
    try {
        std::filesystem::path root = std::filesystem::path(ToStdString(panel.URL.path)) / ToStdString(name);
        std::filesystem::create_directories(root / "src");
        fourideas::core::write_text_file(root / "README.md", "# " + ToStdString(name) + "\n");
        fourideas::core::write_text_file(root / "src" / "main.py", "print('Hello from fourIDEas')\n");
        [self openProjectAt:root];
    } catch (const std::exception& error) {
        [self showError:ToNSString(error.what())];
    }
}

- (void)cloneRepository:(id)sender {
    NSString* url = [self prompt:@"Clone Repository" info:@"Enter a Git repository URL." placeholder:@"https://github.com/user/project.git"];
    if (!url || url.length == 0) return;
    NSOpenPanel* panel = [NSOpenPanel openPanel];
    panel.canChooseDirectories = YES;
    panel.canChooseFiles = NO;
    panel.prompt = @"Clone Into";
    if ([panel runModal] != NSModalResponseOK) return;
    ToolInfo git = [self toolNamed:"git"];
    if (!git.found) {
        [self appendOutput:"Git is missing. " + git.setupHint + "\n"];
        return;
    }
    fourideas::core::ProcessResult result = fourideas::core::run_command_in_directory(
        fourideas::core::shell_quote(git.path) + " clone " + fourideas::core::shell_quote(ToStdString(url)),
        std::filesystem::path(ToStdString(panel.URL.path)));
    [self appendOutput:result.output + "\n(exit " + std::to_string(result.exitCode) + ")\n"];
}

- (void)createVirtualEnvironment:(id)sender {
    if (_projectRoot.empty()) return;
    [self appendRun:"Creating .venv with python3 or selected interpreter...\n"];
    fourideas::core::ProcessResult result = fourideas::core::create_virtual_environment(_projectRoot);
    [self appendRun:result.output + "\n(exit " + std::to_string(result.exitCode) + ")\n"];
    [self refreshPythonEnvironments];
}

- (void)importVirtualEnvironment:(id)sender {
    if (_projectRoot.empty()) return;
    NSOpenPanel* panel = [NSOpenPanel openPanel];
    panel.canChooseDirectories = YES;
    panel.canChooseFiles = YES;
    panel.allowsMultipleSelection = NO;
    panel.prompt = @"Import Venv";
    panel.message = @"Choose an existing venv folder or Python executable.";
    if ([panel runModal] != NSModalResponseOK) return;

    std::filesystem::path selected = ToStdString(panel.URL.path);
    std::filesystem::path interpreter = selected;
    if (std::filesystem::is_directory(selected)) {
#ifdef _WIN32
        interpreter = selected / "Scripts" / "python.exe";
#else
        interpreter = selected / "bin" / "python";
#endif
    }
    if (!std::filesystem::exists(interpreter)) {
        [self appendPackages:"Import failed: selected path does not contain a Python executable.\n"];
        return;
    }

    std::filesystem::create_directories(_projectRoot / ".fourideas");
    fourideas::core::atomic_write_text_file(_projectRoot / ".fourideas" / "python-interpreter.txt", interpreter.string() + "\n");
    [self refreshPythonEnvironments];
    [self showSidebarInfoWithTitle:@"Python" body:[self pythonSidebarBody]];
    [self appendPackages:"Imported Python interpreter: " + interpreter.string() + "\n"];
}

- (void)refreshRepositories:(id)sender {
    if (!_repositoryPopup || _projectRoot.empty()) return;
    _repositories = fourideas::core::scan_package_repositories(_projectRoot, _paths);
    [_repositoryPopup removeAllItems];
    for (const PackageRepository& repository : _repositories) {
        [_repositoryPopup addItemWithTitle:ToNSString(repository.name)];
    }
}

- (PackageRepository)selectedRepository {
    NSInteger index = _repositoryPopup.indexOfSelectedItem;
    if (index >= 0 && index < static_cast<NSInteger>(_repositories.size())) {
        return _repositories[static_cast<std::size_t>(index)];
    }
    return {"pip", {}, true};
}

- (void)installPackage:(id)sender {
    fourideas::core::PythonEnvironment environment = fourideas::core::discover_python_environment(_projectRoot);
    PackageRepository repository = [self selectedRepository];
    std::string packageName = ToStdString(_packageField.stringValue);
    [self appendPackages:"Installing " + packageName + "...\n"];
    FourIdeasController* controller = self;
    std::thread([controller, environment, repository, packageName]() {
        fourideas::core::ProcessResult result = fourideas::core::install_package(environment, repository, packageName);
        [controller appendPackagesOnMain:result.output + "\n(exit " + std::to_string(result.exitCode) + ")\n"];
    }).detach();
}

- (void)uninstallPackage:(id)sender {
    fourideas::core::PythonEnvironment environment = fourideas::core::discover_python_environment(_projectRoot);
    std::string packageName = ToStdString(_packageField.stringValue);
    [self appendPackages:"Uninstalling " + packageName + "...\n"];
    FourIdeasController* controller = self;
    std::thread([controller, environment, packageName]() {
        fourideas::core::ProcessResult result = fourideas::core::uninstall_package(environment, packageName);
        [controller appendPackagesOnMain:result.output + "\n(exit " + std::to_string(result.exitCode) + ")\n"];
    }).detach();
}

- (void)upgradePackage:(id)sender {
    fourideas::core::PythonEnvironment environment = fourideas::core::discover_python_environment(_projectRoot);
    PackageRepository repository = [self selectedRepository];
    std::string packageName = ToStdString(_packageField.stringValue);
    [self appendPackages:"Upgrading " + packageName + "...\n"];
    FourIdeasController* controller = self;
    std::thread([controller, environment, repository, packageName]() {
        fourideas::core::ProcessResult result = fourideas::core::upgrade_package(environment, repository, packageName);
        [controller appendPackagesOnMain:result.output + "\n(exit " + std::to_string(result.exitCode) + ")\n"];
    }).detach();
}

- (void)showPackageDetails:(id)sender {
    fourideas::core::PythonEnvironment environment = fourideas::core::discover_python_environment(_projectRoot);
    std::string packageName = ToStdString(_packageField.stringValue);
    FourIdeasController* controller = self;
    std::thread([controller, environment, packageName]() {
        fourideas::core::ProcessResult result = fourideas::core::show_package_details(environment, packageName);
        [controller appendPackagesOnMain:result.output + "\n(exit " + std::to_string(result.exitCode) + ")\n"];
    }).detach();
}

- (void)listInstalledPackages:(id)sender {
    fourideas::core::PythonEnvironment environment = fourideas::core::discover_python_environment(_projectRoot);
    [self appendPackages:"Refreshing installed packages...\n"];
    FourIdeasController* controller = self;
    std::thread([controller, environment]() {
        fourideas::core::ProcessResult result = fourideas::core::list_installed_packages(environment);
        [controller appendPackagesOnMain:result.output + "\n(exit " + std::to_string(result.exitCode) + ")\n"];
    }).detach();
}

- (void)addPluginTemplate:(id)sender {
    if (_projectRoot.empty()) return;
    std::filesystem::path target = _projectRoot / ".fourideas" / "package_repositories" / "example_repo.py";
    if (std::filesystem::exists(target)) {
        [self appendPackages:"Plugin template already exists.\n"];
        return;
    }
    const std::string text =
        "import subprocess\n"
        "import sys\n\n"
        "def install(package):\n"
        "    return subprocess.call([sys.executable, '-m', 'pip', 'install', package])\n\n"
        "def upgrade(package):\n"
        "    return subprocess.call([sys.executable, '-m', 'pip', 'install', '--upgrade', package])\n\n"
        "if __name__ == '__main__':\n"
        "    if len(sys.argv) < 3:\n"
        "        print('expected: install|upgrade <package>')\n"
        "        sys.exit(2)\n"
        "    sys.exit(install(sys.argv[2]) if sys.argv[1] == 'install' else upgrade(sys.argv[2]))\n";
    fourideas::core::write_text_file(target, text);
    [self refreshRepositories:nil];
    [self appendPackages:"Created plugin template: " + target.string() + "\n"];
}

- (void)showSettings:(id)sender {
    NSAlert* alert = [[NSAlert alloc] init];
    alert.messageText = @"Settings";
    alert.informativeText = ToNSString("Application settings are stored at:\n" + _paths.settingsFile.string() +
                                       "\n\nTheme: dark / light / system\nEditor font size: " + std::to_string(_settings.editor.fontSize));
    [alert addButtonWithTitle:@"OK"];
    [alert runModal];
}

- (void)showKeyboardShortcuts:(id)sender {
    std::string text;
    for (const auto& command : _commands.commands()) {
        text += command.shortcut + "  " + command.title + "\n";
    }
    NSAlert* alert = [[NSAlert alloc] init];
    alert.messageText = @"Keyboard Shortcuts";
    alert.informativeText = ToNSString(text);
    [alert addButtonWithTitle:@"OK"];
    [alert runModal];
}

- (void)openDocumentation:(id)sender {
    [self appendOutput:"Documentation lives in the docs/ directory of this repository.\n"];
}

- (void)startDebugging:(id)sender { [self appendOutput:"Debugger architecture is ready; LLDB adapter implementation is next.\n"]; }
- (void)stopTasks:(id)sender { if (_terminal) _terminal->interrupt(); [self appendOutput:"Stop requested.\n"]; }
- (void)toggleAssistant:(id)sender { [self setAssistantVisible:!_assistantVisible]; }
- (void)newAIChat:(id)sender { _assistantTranscript.string = @"New chat. Configure a provider before sending requests.\n"; }
- (void)addCurrentFileToAI:(id)sender { EditorTabState* tab = [self activeTab]; if (tab) [self appendText:_assistantTranscript text:"Added context: " + tab->path.string() + "\n"]; }
- (void)showAIProviderSettings:(id)sender { [self showSettings:nil]; }
- (void)sendAIMessage:(id)sender { [self appendText:_assistantTranscript text:"Provider not configured. Message queued locally: " + ToStdString(_assistantInput.stringValue) + "\n"]; _assistantInput.stringValue = @""; }
- (void)newTerminal:(id)sender { if (_terminal) _terminal->stop(); [self startTerminalIfNeeded]; }
- (void)restartTerminal:(id)sender { if (_terminal) _terminal->stop(); [self appendTerminal:"Restarting terminal...\n"]; [self startTerminalIfNeeded]; }
- (void)interruptTerminal:(id)sender { if (_terminal) _terminal->interrupt(); }
- (void)clearTerminal:(id)sender { _terminalView.string = @""; }
- (void)clearBuildOutput:(id)sender { _buildOutput.string = @""; }
- (void)clearRunOutput:(id)sender { _runOutput.string = @""; }
- (void)clearProblems:(id)sender { _problemsView.string = @""; }
- (void)clearOutput:(id)sender { _outputView.string = @""; }
- (void)copyActiveOutput:(id)sender { [[NSPasteboard generalPasteboard] clearContents]; [[NSPasteboard generalPasteboard] setString:_outputView.string forType:NSPasteboardTypeString]; }
- (void)toggleTimestamps:(id)sender { [self appendOutput:"Timestamp toggle is stored in the output panel interface.\n"]; }
- (void)filterOutput:(id)sender { [self appendOutput:"Output filtering interface is available; backend filtering is next.\n"]; }
- (void)toggleTerminal:(id)sender { [_bottomTabs selectTabViewItemWithIdentifier:@"Terminal"]; }

- (void)showError:(NSString*)message {
    [self appendOutput:"Error: " + ToStdString(message) + "\n"];
    NSAlert* alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = @"fourIDEas";
    alert.informativeText = message;
    [alert addButtonWithTitle:@"OK"];
    [alert runModal];
}

@end

@interface FourIdeasAppDelegate : NSObject <NSApplicationDelegate>
- (instancetype)initWithConfig:(const fourideas::native::NativeAppConfig&)config;
@end

@implementation FourIdeasAppDelegate {
    fourideas::native::NativeAppConfig _config;
    FourIdeasController* _controller;
}

- (instancetype)initWithConfig:(const fourideas::native::NativeAppConfig&)config {
    self = [super init];
    if (self) {
        _config = config;
    }
    return self;
}

- (void)applicationDidFinishLaunching:(NSNotification*)notification {
    _controller = [[FourIdeasController alloc] initWithTitle:ToNSString(_config.title)
                                                       width:_config.width
                                                      height:_config.height
                                                     project:_config.initialProject];
    [self buildMenu];
    [_controller.window center];
    [_controller showWindow:self];
    [NSApp activateIgnoringOtherApps:YES];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)sender {
    return YES;
}

- (void)addMenu:(NSMenu*)menu title:(NSString*)title items:(NSArray<NSArray*>*)items {
    NSMenuItem* root = [[NSMenuItem alloc] init];
    root.submenu = [[NSMenu alloc] initWithTitle:title];
    for (NSArray* item in items) {
        if ([item[0] isEqualToString:@"-"]) {
            [root.submenu addItem:[NSMenuItem separatorItem]];
            continue;
        }
        NSMenuItem* menuItem = [[NSMenuItem alloc] initWithTitle:item[0] action:NSSelectorFromString(item[1]) keyEquivalent:item[2]];
        if (item.count > 3) {
            menuItem.keyEquivalentModifierMask = [item[3] unsignedIntegerValue];
        }
        menuItem.target = [item[1] isEqualToString:@"terminate:"] ? nil : _controller;
        [root.submenu addItem:menuItem];
    }
    [menu addItem:root];
}

- (void)buildMenu {
    NSMenu* menuBar = [[NSMenu alloc] init];
    NSApp.mainMenu = menuBar;

    NSEventModifierFlags cmd = NSEventModifierFlagCommand;
    NSEventModifierFlags shift = NSEventModifierFlagShift;
    NSEventModifierFlags opt = NSEventModifierFlagOption;
    NSEventModifierFlags ctrl = NSEventModifierFlagControl;

    [self addMenu:menuBar title:@"fourIDEas" items:@[
        @[@"Settings", @"showSettings:", @",", @(cmd)],
        @[@"-", @"", @""],
        @[@"Quit fourIDEas", @"terminate:", @"q", @(cmd)]
    ]];
    [self addMenu:menuBar title:@"File" items:@[
        @[@"Open Project", @"openProject:", @"o", @(cmd)],
        @[@"New File", @"createFile:", @"n", @(cmd)],
        @[@"Save", @"saveCurrentFile:", @"s", @(cmd)],
        @[@"Save All", @"saveAll:", @"s", @(cmd | opt)]
    ]];
    [self addMenu:menuBar title:@"Edit" items:@[
        @[@"Undo", @"undo:", @"z", @(cmd)],
        @[@"Redo", @"redo:", @"Z", @(cmd | shift)],
        @[@"Cut", @"cut:", @"x", @(cmd)],
        @[@"Copy", @"copy:", @"c", @(cmd)],
        @[@"Paste", @"paste:", @"v", @(cmd)],
        @[@"Find", @"performFindPanelAction:", @"f", @(cmd)]
    ]];
    [self addMenu:menuBar title:@"View" items:@[
        @[@"Command Palette", @"showCommandPalette:", @"P", @(cmd | shift)],
        @[@"Quick Open", @"showQuickOpen:", @"p", @(cmd)],
        @[@"Toggle Terminal", @"toggleTerminal:", @"`", @(ctrl)]
    ]];
    [self addMenu:menuBar title:@"Navigate" items:@[
        @[@"Search Project", @"showSearch:", @"F", @(cmd | shift)]
    ]];
    [self addMenu:menuBar title:@"Build" items:@[
        @[@"Build Project", @"buildProject:", @"b", @(cmd)]
    ]];
    [self addMenu:menuBar title:@"Run" items:@[
        @[@"Run", @"runCurrentFile:", @"r", @(cmd)],
        @[@"Debug", @"startDebugging:", @"D", @(cmd | shift)],
        @[@"Stop", @"stopTasks:", @".", @(cmd)]
    ]];
    [self addMenu:menuBar title:@"Git" items:@[
        @[@"Refresh Status", @"refreshGitStatus", @"", @(cmd)]
    ]];
    [self addMenu:menuBar title:@"Tools" items:@[
        @[@"Create Virtual Environment", @"createVirtualEnvironment:", @"", @(cmd)]
    ]];
    [self addMenu:menuBar title:@"Window" items:@[]];
    [self addMenu:menuBar title:@"Help" items:@[
        @[@"Documentation", @"openDocumentation:", @"", @(cmd)],
        @[@"Keyboard Shortcuts", @"showKeyboardShortcuts:", @"", @(cmd)]
    ]];
}

@end

namespace fourideas::native {

int run_native_app(int argc, char** argv, const NativeAppConfig& config) {
    (void)argc;
    (void)argv;
    @autoreleasepool {
        NSApplication* app = [NSApplication sharedApplication];
        app.activationPolicy = NSApplicationActivationPolicyRegular;
        FourIdeasAppDelegate* delegate = [[FourIdeasAppDelegate alloc] initWithConfig:config];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}

}  // namespace fourideas::native
