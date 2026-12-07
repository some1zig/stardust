// astname: this file just detetcts the username and hostname.
const std = @import("std");
const root = @import("../root.zig");

var hostnameBuf: [std.posix.HOST_NAME_MAX]u8 = undefined;
pub fn detectUser(init: std.process.Init) ?[]const u8 {
    if (init.environ_map.get("USER")) |user| {
        return user;
    }
    return null;
}
pub fn detectHost(buf: *[std.posix.HOST_NAME_MAX]u8) ?[]const u8 {
    if (std.posix.gethostname(buf)) |hostname| {
        if (hostname.len > 0) {
            return hostname;
        }
    } else |_| {}
    return null;
}

pub fn sdDetectUsername() ?[]const u8 {
    const envInit = root.initHandle orelse return null;
    return detectUser(envInit);
}

pub fn sdDetectHostname() ?[]const u8 {
    return detectHost(&hostnameBuf);
}
