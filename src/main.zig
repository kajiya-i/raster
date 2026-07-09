//! Demo entry point: projects the eight corners of a cube through a
//! model-view-projection pipeline and writes the plotted points to `cube.ppm`.

const std = @import("std");
const image = @import("image");
const math = @import("raster").math;

const Vec3 = math.Vec3;
const Mat4 = math.Mat4;

/// Builds the framebuffer, transforms the cube corners into screen space,
/// plots them, and writes the result as a PPM image.
pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    const width: u32 = 640;
    const height: u32 = 480;

    var fb = try image.Image(.rgb).init(gpa, width, height);
    defer fb.deinit();
    for (fb.pixels) |*px| px.* = .{ .r = 15, .g = 15, .b = 25 };

    const corners = [_]Vec3{
        math.vec3(-1, -1, -1), math.vec3(1, -1, -1),
        math.vec3(1, 1, -1),   math.vec3(-1, 1, -1),
        math.vec3(-1, -1, 1),  math.vec3(1, -1, 1),
        math.vec3(1, 1, 1),    math.vec3(-1, 1, 1),
    };

    const model = Mat4.rotationY(math.radians(30)).mul(Mat4.rotationX(math.radians(20)));
    const view = Mat4.lookAt(math.vec3(0, 0, 5), math.vec3(0, 0, 0), math.vec3(0, 1, 0));
    const aspect = @as(f32, @floatFromInt(width)) / @as(f32, @floatFromInt(height));
    const proj = Mat4.perspective(math.radians(60), aspect, 0.1, 100.0);
    const mvp = proj.mul(view).mul(model);

    for (corners) |c| {
        const clip = mvp.mulVec4(c.toVec4(1.0));
        if (clip.w() <= 0) continue; 

        const ndc_x = clip.x() / clip.w();
        const ndc_y = clip.y() / clip.w();

        const sx = (ndc_x * 0.5 + 0.5) * (@as(f32, @floatFromInt(width)));
        const sy = (1.0 - (ndc_y * 0.5 + 0.5)) * @as(f32, @floatFromInt(height));

        plotDot(&fb, sx, sy);
    }

    try image.writePpm(io, gpa, "cube.ppm", fb);
    std.debug.print("wrote cube.ppm ({d}x{d})\n", .{ width, height });
}

/// Draws a 5x5 white square centered at pixel `(fx, fy)`, clipped to the
/// framebuffer bounds.
fn plotDot(fb: anytype, fx: f32, fy: f32) void {
    const cx: i32 = @intFromFloat(fx);
    const cy: i32 = @intFromFloat(fy);
    const w: i32 = @intCast(fb.width);
    const h: i32 = @intCast(fb.height);

    var dy: i32 = -2;
    while (dy <= 2) : (dy += 1) {
        var dx: i32 = -2;
        while (dx <= 2) : (dx += 1) {
            const px = cx + dx;
            const py = cy + dy;
            if (px < 0 or py < 0 or px >= w or py >= h) continue;
            fb.at(@intCast(px), @intCast(py)).* = .{ .r = 255, .g = 255, .b = 255 };
        }
    }
}
