/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "CommandRegistry.hpp"

namespace fourideas::app {

void CommandRegistry::register_command(Command command) {
    if (Command* existing = find(command.id)) {
        *existing = std::move(command);
        return;
    }
    commands_.push_back(std::move(command));
}

const std::vector<Command>& CommandRegistry::commands() const {
    return commands_;
}

Command* CommandRegistry::find(const std::string& id) {
    for (Command& command : commands_) {
        if (command.id == id) {
            return &command;
        }
    }
    return nullptr;
}

bool CommandRegistry::run(const std::string& id) {
    Command* command = find(id);
    if (!command || !command->enabled || !command->action) {
        return false;
    }
    command->action();
    return true;
}

}  // namespace fourideas::app
