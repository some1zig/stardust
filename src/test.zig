const stardust = @import("root.zig");
const std = @import("std");

var exeOut: [4096]u8 = undefined;

pub fn main(init: std.process.Init) !void {
    _ = stardust.init(init);
    std.debug.print("Shell -> {s}", .{stardust.detectShellString(&exeOut).?.name});
}
