const std = @import("std");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Expose as an importable Zig module for downstream packages
    const lib_mod = b.addModule("ankiz-lib", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    const cli_mod = b.addModule("ankiz-cli", .{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    const lib_check = b.addExecutable(.{
        .name = "foo",
        .root_module = lib_mod,
    });

    // Build a static library (.a / .lib) into zig-out/lib/
    const lib = b.addLibrary(.{
        .name = "ankiz-lib",
        .linkage = .static,
        .root_module = lib_mod,
    });

    const zstd_dep = b.dependency("zstd", .{
        .target = target,
        .optimize = optimize,
    });

    cli_mod.addImport("zstd", zstd_dep.module("zstd"));
    lib_mod.addImport("zstd", zstd_dep.module("zstd"));

    const exe = b.addExecutable(.{
        .name = "app",
        .root_module = cli_mod,
    });
    b.installArtifact(exe);
    b.installArtifact(lib);

    // 2. Run Step (zig build run)
    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();
    const run_step = b.step("run", "Run the application");
    run_step.dependOn(&run_cmd.step);

    const unit_tests = b.addTest(.{
        .root_module = lib_mod,
        .test_runner = .{ .path = b.path("test_runner.zig"), .mode = .simple },
    });

    const run_tests = b.addRunArtifact(unit_tests);
    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&run_tests.step);

    const check = b.step("check", "Check is lib compiles");
    check.dependOn(&lib_check.step);
}
