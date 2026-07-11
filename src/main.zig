const std = @import("std");
const raster = @import("raster");
const window_mod = @import("window.zig");

const math = raster.math;
const Vec3 = math.Vec3;
const Mat4 = math.Mat4;
const Framebuffer = raster.Framebuffer;
const Vert = raster.draw.Vert;

fn renderCube(fb: *Framebuffer, angle_y: f32) void {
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

    const w: f32 = @floatFromInt(fb.width());
    const h: f32 = @floatFromInt(fb.height());

    const model = Mat4.rotationY(angle_y).mul(Mat4.rotationX(math.radians(20)));
    const view = Mat4.lookAt(math.vec3(0, 0, 5), math.vec3(0, 0, 0), math.vec3(0, 1, 0));
    const proj = Mat4.perspective(math.radians(60), w / h, 0.1, 100.0);
    const mvp = proj.mul(view).mul(model);

    var pts: [8]Vert = undefined;
    var ok: [8]bool = undefined;
    for (corners, 0..) |cn, i| {
        const clip = mvp.mulVec4(cn.toVec4(1.0));
        if (clip.w() <= 0) {
            ok[i] = false;
            continue;
        }
        const inv_w = 1.0 / clip.w();
        pts[i] = .{
            .x = (clip.x() * inv_w * 0.5 + 0.5) * w,
            .y = (1.0 - (clip.y() * inv_w * 0.5 + 0.5)) * h,
            .z = clip.z() * inv_w,
        };
        ok[i] = true;
    }
 
    for (faces) |f| {
        const v0 = f.idx[0];
        const v1 = f.idx[1];
        const v2 = f.idx[2];
        const v3 = f.idx[3];
        if (!ok[v0] or !ok[v1] or !ok[v2] or !ok[v3]) continue;
        raster.draw.triangle(fb, pts[v0], pts[v1], pts[v2], f.color);
        raster.draw.triangle(fb, pts[v0], pts[v2], pts[v3], f.color);
    }
}

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
 
    const width: u32 = 640;
    const height: u32 = 480;
 
    var fb = try Framebuffer.init(gpa, width, height);
    defer fb.deinit();
 
    var win = try window_mod.Window.init("raster software renderer", width, height);
    defer win.deinit();
 
    var angle: f32 = 0;
    while (!win.shouldClose()) {
        renderCube(&fb, angle);
        win.present(fb);
        win.delay(16);
        angle += 0.02;
    }
}
