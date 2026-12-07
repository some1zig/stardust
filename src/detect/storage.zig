const builtin = @import("builtin");
const std = @import("std");

pub const DiskInfo = struct {
    totalBytes: u64,
    freeBytes: u64,
    availBytes: u64,
    usedBytes: u64,

    pub const GbInfo = struct {
        totalGb: u64,
        freeGb: u64,
        availGb: u64,
        usedGb: u64,
    };

    pub fn toGb(self: DiskInfo) GbInfo {
        const gb = 1024 * 1024 * 1024;
        return .{
            .totalGb = self.totalBytes / gb,
            .freeGb = self.freeBytes / gb,
            .availGb = self.availBytes / gb,
            .usedGb = self.usedBytes / gb,
        };
    }
};

const Statfs = extern struct {
    f_type: c_long,
    f_bsize: c_long,
    f_blocks: u64,
    f_bfree: u64,
    f_bavail: u64,
    f_files: u64,
    f_ffree: u64,
    f_fsid: [2]c_int,
    f_namelen: c_long,
    f_frsize: c_long,
    f_flags: c_long,
    f_spare: [4]c_long,
};

pub fn sdDetectDiskUsage(targetPath: []const u8) ?DiskInfo {
    if (comptime builtin.os.tag != .linux) return null;

    var pathBuf: [std.fs.max_path_bytes]u8 = undefined;
    if (targetPath.len >= pathBuf.len) return null;
    @memcpy(pathBuf[0..targetPath.len], targetPath);
    pathBuf[targetPath.len] = 0;
    const zPath: [*:0]const u8 = @ptrCast(&pathBuf);

    var st: Statfs = undefined;
    const rc = std.os.linux.syscall2(.statfs, @intFromPtr(zPath), @intFromPtr(&st));
    if (std.posix.errno(rc) != .SUCCESS) return null;

    const blockSize: u64 = @intCast(if (st.f_frsize > 0) st.f_frsize else st.f_bsize);
    if (blockSize == 0) return null;

    const totalBytes = st.f_blocks * blockSize;
    const freeBytes = st.f_bfree * blockSize;
    const availBytes = st.f_bavail * blockSize;
    const usedBytes = if (totalBytes >= freeBytes) totalBytes - freeBytes else 0;

    return .{
        .totalBytes = totalBytes,
        .freeBytes = freeBytes,
        .availBytes = availBytes,
        .usedBytes = usedBytes,
    };
}
