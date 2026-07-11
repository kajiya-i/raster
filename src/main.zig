const std = @import("std");
const raster = @import("raster");
const image = @import("image");
const window_mod = @import("window.zig");

const math = raster.math;
const Vec3 = math.Vec3;
const Mat4 = math.Mat4;
const Framebuffer = raster.Framebuffer;
const Vert = raster.draw.Vert;
const TexVert = raster.draw.TexVert;

fn makeChecker(allocator: std.mem.Allocator, size: u32, cells: u32) !image.Image(.rgb) {
    var tex = try image.Image(.rgb).init(allocator, size, size);
    const cell = size / cells;
    var y: u32 = 0;
    while (y < size) : (y += 1) {
        var x: u32 = 0;
        while (x < size) : (x += 1) {
            const on = ((x / cell) + (y / cell)) % 2 == 0;
            tex.at(x, y).* = if (on)
                .{ .r = 230, .g = 230, .b = 240 }
            else
                .{ .r = 40, .g = 40, .b = 70 };
        }
    }
    return tex;
}

fn renderCube(fb: *Framebuffer, tex: image.Image(.rgb), angle_x: f32, angle_y: f32) void {
    fb.clear(raster.rgb(15, 15, 25));

    const corners = [_]Vec3{
        math.vec3(-1, -1, -1), math.vec3(1, -1, -1),
        math.vec3(1, 1, -1),   math.vec3(-1, 1, -1),
        math.vec3(-1, -1, 1),  math.vec3(1, -1, 1),
        math.vec3(1, 1, 1),    math.vec3(-1, 1, 1),
    };

    const faces = [_][4]usize{
        .{ 4, 5, 6, 7 },
        .{ 1, 0, 3, 2 },
        .{ 0, 4, 7, 3 },
        .{ 5, 1, 2, 6 },
        .{ 3, 7, 6, 2 },
        .{ 0, 1, 5, 4 },
    };
    const uvs = [4][2]f32{ .{ 0, 0 }, .{ 1, 0 }, .{ 1, 1 }, .{ 0, 1 } };

    const w: f32 = @floatFromInt(fb.width());
    const h: f32 = @floatFromInt(fb.height());

    const model = Mat4.rotationY(angle_y).mul(Mat4.rotationX(angle_x));
    const view = Mat4.lookAt(math.vec3(0, 0, 5), math.vec3(0, 0, 0), math.vec3(0, 1, 0));
    const proj = Mat4.perspective(math.radians(60), w / h, 0.1, 100.0);
    const mvp = proj.mul(view).mul(model);

    const P = struct { x: f32, y: f32, z: f32, iw: f32 };
    var pts: [8]P = undefined;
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
            .iw = inv_w,
        };
        ok[i] = true;
    }
 
    for (faces) |f| {
        if (!ok[f[0]] or !ok[f[1]] or !ok[f[2]] or !ok[f[3]]) continue;
        var tv: [4]TexVert = undefined;
        for (0..4) |k| {
            const p = pts[f[k]];
            tv[k] = .{ .x = p.x, .y = p.y, .z = p.z, .inv_w = p.iw, .u = uvs[k][0], .v = uvs[k][1] };
        }
        raster.draw.triangleTextured(fb, tv[0], tv[1], tv[2], tex);
        raster.draw.triangleTextured(fb, tv[0], tv[2], tv[3], tex);
    }
}

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
 
    const width: u32 = 640;
    const height: u32 = 480;
 
    var fb = try Framebuffer.init(gpa, width, height);
    defer fb.deinit();

    var tex = try makeChecker(gpa, 256, 8);
    defer tex.deinit();
 
    var win = try window_mod.Window.init("raster software renderer", width, height);
    defer win.deinit();

    var angle_x: f32 = math.radians(20);
    var angle_y: f32 = 0;
    var auto_rotate = true;
    const speed: f32 = 0.04;

    while (true) {
        const input = win.pollInput();
        if (input.quit) break;
        if (input.toggle_pause) auto_rotate = !auto_rotate;

        var manual = false;
        if (input.left) {
            angle_y -= speed;
            manual = true;
        }
        if (input.right) {
            angle_y += speed;
            manual = true;
        }
        if (input.up) {
            angle_x -= speed;
            manual = true;
        }
        if (input.down) {
            angle_x += speed;
            manual = true;
        }

        if (auto_rotate and !manual) angle_y += 0.02;

        renderCube(&fb, tex, angle_x, angle_y);
        win.present(fb);
        win.delay(16);   
    }
}
