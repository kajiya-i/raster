//! Demo entry point: projects the eight corners of a cube through a
//! model-view-projection pipeline and writes the plotted points to `cube.ppm`.

const std = @import("std");
const raster = @import("raster");

const math = raster.math;
const Vec3 = math.Vec3;
const Mat4 = math.Mat4;
const Framebuffer = raster.Framebuffer;

/// Builds the framebuffer, transforms the cube corners into screen space,
/// plots them, and writes the result as a PPM image.
pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    const width: u32 = 640;
    const height: u32 = 480;

    var fb = try Framebuffer.init(gpa, width, height);
    defer fb.deinit();
    fb.clear(raster.rgb(15, 15, 25));

    const corners = [_]Vec3{
        math.vec3(-1, -1, -1), math.vec3(1, -1, -1),
        math.vec3(1, 1, -1),   math.vec3(-1, 1, -1),
        math.vec3(-1, -1, 1),  math.vec3(1, -1, 1),
        math.vec3(1, 1, 1),    math.vec3(-1, 1, 1),
    };

    const edges = [_][2]usize{
        .{ 0, 1 }, .{ 1, 2 }, .{ 2, 3 }, .{ 3, 0 },
        .{ 4, 5 }, .{ 5, 6 }, .{ 6, 7 }, .{ 7, 4 },
        .{ 0, 4 }, .{ 1, 5 }, .{ 2, 6 }, .{ 3, 7 },
    };

    const model = Mat4.rotationY(math.radians(30)).mul(Mat4.rotationX(math.radians(20)));
    const view = Mat4.lookAt(math.vec3(0, 0, 5), math.vec3(0, 0, 0), math.vec3(0, 1, 0));
    const aspect = @as(f32, @floatFromInt(width)) / @as(f32, @floatFromInt(height));
    const proj = Mat4.perspective(math.radians(60), aspect, 0.1, 100.0);
    const mvp = proj.mul(view).mul(model);

    var screen: [8][2]i32 = undefined;
    var visible: [8]bool = undefined;
    for (corners, 0..) |c, i| {
        const clip = mvp.mulVec4(c.toVec4(1.0));
        if (clip.w() <= 0) {
            visible[i] = false;
            continue;
        }
        const ndc_x = clip.x() / clip.w();
        const ndc_y = clip.y() / clip.w();
        const sx = (ndc_x * 0.5 + 0.5) * (@as(f32, @floatFromInt(width)));
        const sy = (1.0 - (ndc_y * 0.5 + 0.5)) * @as(f32, @floatFromInt(height));
        screen[i] = .{ @intFromFloat(sx), @intFromFloat(sy) };
        visible[i] = true;
    }
    const wire = raster.rgb(230, 230, 240);
    for (edges) |e| {
        const a = e[0];
        const b = e[1];
        if (!visible[a] or !visible[b]) continue;
        raster.draw.line(&fb, screen[a][0], screen[a][1], screen[b][0], screen[b][1], wire);
    }

    try fb.save(io, gpa, "cube.ppm");
    std.debug.print("wrote cube.ppm ({d}x{d})\n", .{ width, height });
}
