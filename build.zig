const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const nyxDep = b.dependency("nyx", .{
        .target = target,
        .optimize = optimize,
    });
    const nyx = nyxDep.module("nyx");

    const vxrtDep = b.dependency("vxrt", .{
        .target = target,
        .optimize = optimize,
    });
    const vxrt = vxrtDep.module("vxrt");

    const stardust = b.addModule("stardust", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });
    stardust.addImport("nyx", nyx);
    stardust.addImport("vxrt", vxrt);

    const tests = b.addTest(.{ .root_module = stardust });
    const runTests = b.addRunArtifact(tests);
    const testStep = b.step("test", "Run stardust tests");
    testStep.dependOn(&runTests.step);
}
