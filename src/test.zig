const stardust = @import("root.zig");
const std = @import("std");

var exeOut: [4096]u8 = undefined;

fn findFishVersion(buf: []const u8) ?[]const u8 {
    const lead = "package_name";
    const tail = "version";
    var from: usize = 0;
    while (std.mem.indexOfPos(u8, buf, from, lead)) |p| {
        const s = p + lead.len;
        // version starts with a digit and runs until the "version" literal
        if (s < buf.len and std.ascii.isDigit(buf[s])) {
            const window = buf[s..@min(buf.len, s + 64)];
            if (std.mem.indexOf(u8, window, tail)) |e| {
                if (e >= 5) return window[0..e]; // "4.9.3", or "4.9.3-12-gabc123"
            }
        }
        from = p + 1;
    }
    return null;
}

pub fn main(init: std.process.Init) !void {
    _ = stardust.init(init);
    if (stardust.detectShellString(&exeOut)) |shell| {
        std.debug.print("Shell -> {s}\n", .{shell.name});
        //        std.debug.print("version -> {s}\n", .{shell.version orelse ""});
    } else {
        std.debug.print("Shell -> null\n", .{});
    }
}
