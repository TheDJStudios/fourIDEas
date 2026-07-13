/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#pragma once

#include <filesystem>
#include <memory>
#include <string>

namespace fourideas::terminal {

class TerminalSession {
public:
    virtual ~TerminalSession() = default;
    virtual bool start(const std::filesystem::path& workingDirectory, const std::string& shell) = 0;
    virtual void write(const std::string& input) = 0;
    virtual std::string read_available() = 0;
    virtual void resize(int columns, int rows) = 0;
    virtual void interrupt() = 0;
    virtual void stop() = 0;
    virtual bool running() const = 0;
};

std::unique_ptr<TerminalSession> create_terminal_session();
std::string default_user_shell();

}  // namespace fourideas::terminal
