// Asterm: Terminal detector for Stardust
const std = @import("std");
const root = @import("../../root.zig");

// Lookup table to prettify Term names
pub inline fn prettifyName(n: []const u8) []const u8 {
    const prettyName = std.StaticStringMap([]const u8).initComptime(.{
        .{ "zed", "Zed" },
        .{ "vscode", "VS Code" }, // VS Code here is nessecary since switchCode handles that.
        .{ "gnome-terminal", "GNOME Terminal" },
        .{ "kitty", "Kitty" },
        .{ "wezterm", "WezTerm" },
        .{ "xterm-ghostty", "Ghostty" },
        .{ "ghostty", "Ghostty" },
    });
    return prettyName.get(n) orelse n;
}

inline fn checkZdroid(init: std.process.Init, termProgram: []const u8) bool {
    if (std.mem.eql(u8, termProgram, "zed")) {
        if (init.environ_map.contains("ZD_HOSTNAME")) {
            // ZD_HOSTNAME existing means its Zdroid
            return true;
        }
        // ZD_HOSTNAME doesnt exist which means we are probably
        // in Zed.
        return false;
    }
    return false;
}

inline fn checkTermux(init: std.process.Init) bool {
    if (init.environ_map.contains("TERMUX_VERSION")) {
        // if TERMUX_VERSION is set, that means we ARE in Termux.
        return true;
    }
    return false;
}

const code = enum {
    vsCode,
    codeServer,
    none,
};

inline fn checkCode(init: std.process.Init, termProgram: []const u8) code {
    if (std.mem.eql(u8, termProgram, "vscode")) {
        if (checkTermux(init)) {
            // TERMUX_VERSION exists
            // that means its a code-server instance launched from Termux
            return .codeServer;
        }
        // TERMUX_VERISON doesnt exist?
        // that could mean its VS code, though it could be
        // lets check if its ghostty
        // by checking existence of ghostty specific env vars
        if (init.environ_map.contains("GHOSTTY_RESOURCES_DIR")) {
            // yep defo code-server
            return .codeServer;
        }
        // but we only checks 2 terms, hmm..
        // Kitty.
        if (init.environ_map.contains("KITTY_WINDOW_ID")) {
            // mhm
            return .codeServer;
        }
        // TODO: Add more terminals
        return .vsCode;
    }
    return .none;
}

fn switchCode(c: code) []const u8 {
    const n = switch (c) {
        .codeServer => "Code Server",
        .vsCode => "VS Code",
        .none => "",
    };
    return n;
}

pub fn sdDetectTerminalString() ?[]const u8 {
    const init = root.initHandle orelse return null;
    const term = init.environ_map.get("TERM") orelse "/dev/tty";
    if (std.mem.eql(u8, term, "xterm-256color")) {
        // its xterm-256color, nope, thats not good
        // it did NOT detect the terminal properly
        // lets try TERM_PROGRAM
        const termProgram = init.environ_map.get("TERM_PROGRAM") orelse "/dev/tty";
        const isZdroid = checkZdroid(init, termProgram);
        const isCode = checkCode(init, termProgram);
        if (isZdroid) {
            return "ZDroid";
        }
        if (isCode != code.none) {
            return switchCode(isCode);
        }
        if (checkTermux(init)) {
            return "Termux";
        }
        return prettifyName(termProgram);
    }
    return term;
}

pub fn sdDetectTerminalVersion() ?[]const u8 {
    const init = root.initHandle orelse return null;
    const ver = init.environ_map.get("TERMUX_VERSION") orelse return null;
    if (ver.len == 0) return null;
    return ver;
}
