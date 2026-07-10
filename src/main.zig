const std = @import("std");
const raster = @import("raster");

const math = raster.math;
const Vec3 = math.Vec3;
const Mat4 = math.Mat4;
const Framebuffer = raster.Framebuffer;
const Vert = raster.draw.Vert;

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

    const Face = struct { idx: [4]usize, color: raster.Color };
    const faces = [_]Face{
        .{ .idx = .{ 4, 5, 6, 7 }, .color = raster.rgb(220, 80, 80) },
        .{ .idx = .{ 1, 0, 3, 2 }, .color = raster.rgb(80, 200, 90) },
        .{ .idx = .{ 0, 4, 7, 3 }, .color = raster.rgb(90, 120, 230) },
        .{ .idx = .{ 5, 1, 2, 6 }, .color = raster.rgb(230, 200, 80) },
        .{ .idx = .{ 3, 7, 6, 2 }, .color = raster.rgb(90, 210, 210) },
        .{ .idx = .{ 0, 1, 5, 4 }, .color = raster.rgb(210, 100, 200) },
    };

    const model = Mat4.rotationY(math.radians(30)).mul(Mat4.rotationX(math.radians(20)));
    const view = Mat4.lookAt(math.vec3(0, 0, 5), math.vec3(0, 0, 0), math.vec3(0, 1, 0));
    const aspect = @as(f32, @floatFromInt(width)) / @as(f32, @floatFromInt(height));
    const proj = Mat4.perspective(math.radians(60), aspect, 0.1, 100.0);
    const mvp = proj.mul(view).mul(model);

    const fwf = @as(f32, @floatFromInt(width));
    const fhf = @as(f32, @floatFromInt(height));

    var pts: [8]Vert = undefined;
    var ok: [8]bool = undefined;
    for (corners, 0..) |c, i| {
        const clip = mvp.mulVec4(c.toVec4(1.0));
        if (clip.w() <= 0) {
            ok[i] = false;
            continue;
        }
        const inv_w = 1.0 / clip.w();
        const ndc_x = clip.x() * inv_w;
        const ndc_y = clip.y() * inv_w;
        const ndc_z = clip.z() * inv_w;
        pts[i] = .{
            .x = (ndc_x * 0.5 + 0.5) * fwf,
            .y = (1.0 - (ndc_y * 0.5 + 0.5)) * fhf,
            .z = ndc_z,
        };
        ok[i] = true;
    }

    for (faces) |f| {
        const v0 = f.idx[0];
        const v1 = f.idx[1];
        const v2 = f.idx[2];
        const v3 = f.idx[3];
        if (!ok[v0] or !ok[v1] or !ok[v2] or !ok[v3]) continue;
        raster.draw.triangle(&fb, pts[v0], pts[v1], pts[v2], f.color);
        raster.draw.triangle(&fb, pts[v0], pts[v2], pts[v3], f.color);
    }

    try fb.save(io, gpa, "cube.ppm");
    std.debug.print("wrote cube.ppm ({d}x{d})\n", .{ width, height });
}
