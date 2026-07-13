/*
This file contains code originally created by TheDJStudios.
Licensed under the TheDJStudios Noncommercial Public Source License 1.0.
See the LICENSE file for complete terms.
*/
#include "TerminalSession.hpp"

#include <cstdlib>

#ifdef _WIN32

namespace fourideas::terminal {

class StubTerminalSession final : public TerminalSession {
public:
    bool start(const std::filesystem::path&, const std::string&) override {
        running_ = false;
        return false;
    }
    void write(const std::string&) override {}
    std::string read_available() override {
        return "Integrated terminal PTY is not implemented for Windows yet.\n";
    }
    void resize(int, int) override {}
    void interrupt() override {}
    void stop() override {}
    bool running() const override { return running_; }

private:
    bool running_ = false;
};

std::unique_ptr<TerminalSession> create_terminal_session() {
    return std::make_unique<StubTerminalSession>();
}

std::string default_user_shell() {
    return "cmd.exe";
}

}  // namespace fourideas::terminal

#else

#include <fcntl.h>
#include <signal.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <unistd.h>

#if defined(__APPLE__) || defined(__FreeBSD__)
#include <util.h>
#else
#include <pty.h>
#endif

namespace fourideas::terminal {

class PosixPtyTerminalSession final : public TerminalSession {
public:
    ~PosixPtyTerminalSession() override {
        stop();
    }

    bool start(const std::filesystem::path& workingDirectory, const std::string& shell) override {
        if (running_) {
            return true;
        }

        int master = -1;
        pid_t pid = forkpty(&master, nullptr, nullptr, nullptr);
        if (pid < 0) {
            return false;
        }

        if (pid == 0) {
            if (!workingDirectory.empty()) {
                chdir(workingDirectory.c_str());
            }
            setenv("TERM", "xterm-256color", 1);
            const char* argv[] = {shell.c_str(), "-l", nullptr};
            execv(shell.c_str(), const_cast<char* const*>(argv));
            execlp(shell.c_str(), shell.c_str(), "-l", nullptr);
            _exit(127);
        }

        masterFd_ = master;
        childPid_ = pid;
        int flags = fcntl(masterFd_, F_GETFL, 0);
        fcntl(masterFd_, F_SETFL, flags | O_NONBLOCK);
        running_ = true;
        return true;
    }

    void write(const std::string& input) override {
        if (masterFd_ >= 0 && !input.empty()) {
            ::write(masterFd_, input.data(), input.size());
        }
    }

    std::string read_available() override {
        std::string output;
        if (masterFd_ < 0) {
            return output;
        }
        char buffer[4096];
        while (true) {
            ssize_t count = ::read(masterFd_, buffer, sizeof(buffer));
            if (count > 0) {
                output.append(buffer, static_cast<std::size_t>(count));
            } else {
                break;
            }
        }

        int status = 0;
        if (childPid_ > 0 && waitpid(childPid_, &status, WNOHANG) == childPid_) {
            running_ = false;
        }
        return output;
    }

    void resize(int columns, int rows) override {
        if (masterFd_ < 0) {
            return;
        }
        winsize size{};
        size.ws_col = static_cast<unsigned short>(columns);
        size.ws_row = static_cast<unsigned short>(rows);
        ioctl(masterFd_, TIOCSWINSZ, &size);
    }

    void interrupt() override {
        if (childPid_ > 0) {
            kill(-childPid_, SIGINT);
        }
    }

    void stop() override {
        if (childPid_ > 0 && running_) {
            kill(childPid_, SIGHUP);
        }
        if (masterFd_ >= 0) {
            close(masterFd_);
            masterFd_ = -1;
        }
        childPid_ = -1;
        running_ = false;
    }

    bool running() const override {
        return running_;
    }

private:
    int masterFd_ = -1;
    pid_t childPid_ = -1;
    bool running_ = false;
};

std::unique_ptr<TerminalSession> create_terminal_session() {
    return std::make_unique<PosixPtyTerminalSession>();
}

std::string default_user_shell() {
    const char* shell = std::getenv("SHELL");
    if (shell && *shell) {
        return shell;
    }
#ifdef __APPLE__
    return "/bin/zsh";
#else
    return "/bin/sh";
#endif
}

}  // namespace fourideas::terminal

#endif
