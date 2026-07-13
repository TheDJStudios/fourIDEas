/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include <functional>
#include <string>
#include <vector>

namespace fourideas::app {

struct Command {
    std::string id;
    std::string title;
    std::string category;
    std::string shortcut;
    bool enabled = true;
    std::function<void()> action;
};

class CommandRegistry {
public:
    void register_command(Command command);
    const std::vector<Command>& commands() const;
    Command* find(const std::string& id);
    bool run(const std::string& id);

private:
    std::vector<Command> commands_;
};

}  // namespace fourideas::app
