//! Build script: wires up the `raster` library module, the demo executable,
//! and the `run` / `test` steps.

const std = @import("std");

/// Declares modules, artifacts, and build steps for the rasterizer project.
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // The `image` dependency provides framebuffer and PPM output support.
    const image_dep = b.dependency("image", .{
        .target = target,
        .optimize = optimize,
    });
    const image_mod = image_dep.module("image");

    // Public library module exposing the math primitives.
    const raster_mod = b.addModule("raster", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "image", .module = image_mod },
        },
    });

    // Demo executable that renders a cube to cube.ppm.
    const exe = b.addExecutable(.{
        .name = "raster",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "raster", .module = raster_mod },
                .{ .name = "image", .module = image_mod },
            },
        }),
    });
    b.installArtifact(exe);

    // `zig build run` builds and runs the demo, forwarding any extra args.
    const run_step = b.step("run", "Run the app");
    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);

    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    // `zig build test` runs the unit tests in both the library and the exe.
    const mod_tests = b.addTest(.{
        .root_module = raster_mod,
    });
    const run_mod_tests = b.addRunArtifact(mod_tests);

    const exe_tests = b.addTest(.{
        .root_module = exe.root_module,
    });

    const run_exe_tests = b.addRunArtifact(exe_tests);

    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&run_mod_tests.step);
    test_step.dependOn(&run_exe_tests.step);
}
