// astname: this file just detetcts the username and hostname.
const std = @import("std");
const root = @import("../root.zig");

var hostnameBuf: [std.posix.HOST_NAME_MAX]u8 = undefined;
pub fn sdDetectUsername() ?[]const u8 {
    const envInit = root.initHandle orelse return null;
    if (envInit.environ_map.get("USER")) |user| {
        return user;
    }
    return null;
}

pub fn sdDetectHostname() ?[]const u8 {
    if (std.posix.gethostname(&hostnameBuf)) |hostname| {
        if (hostname.len > 0) {
            return hostname;
        }
    } else |_| {}
    return null;
}
