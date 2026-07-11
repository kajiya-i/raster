const std = @import("std");
const image = @import("image");
const math = @import("math.zig");
const Mat4 = math.Mat4;
const Vec3 = math.Vec3;
const mesh_mod = @import("mesh.zig");
const Mesh = mesh_mod.Mesh;
const Vertex = mesh_mod.Vertex;
const fb_mod = @import("framebuffer.zig");
const Framebuffer = fb_mod.Framebuffer;
const Color = fb_mod.Color;

pub const Vert = struct { x: f32, y: f32, z: f32 };

pub const TexVert = struct {
    x: f32,
    y: f32,
    z: f32,
    inv_w: f32,
    u: f32,
    v: f32,
};

pub fn line(fb: *Framebuffer, x0: i32, y0: i32, x1: i32, y1: i32, c: Color) void {
    var x = x0;
    var y = y0;

    const dx: i32 = @intCast(@abs(x1 - x0));
    const dy: i32 = -@as(i32, @intCast(@abs(y1 - y0)));
    const sx: i32 = if (x0 < x1) 1 else -1;
    const sy: i32 = if (y0 < y1) 1 else -1;
    var err: i32 = dx + dy;

    while (true) {
        fb.setPixel(x, y, c);
        if (x == x1 and y == y1) break;
        const e2 = 2 * err;
        if (e2 >= dy) {
            err += dy;
            x += sx;
        }
        if (e2 <= dx) {
            err += dx;
            y += sy;
        }
    }
}

fn edge(ax: f32, ay: f32, bx: f32, by: f32, px: f32, py: f32) f32 {
    return (bx - ax) * (py - ay) - (by - ay) * (px - ax);
}

pub fn triangle(fb: *Framebuffer, a: Vert, b: Vert, c: Vert, color: Color) void {
    const area = edge(a.x, a.y, b.x, b.y, c.x, c.y);
    if (area == 0) return;

    const fw: i32 = @intCast(fb.width());
    const fh: i32 = @intCast(fb.height());
    var min_x: i32 = @intFromFloat(@floor(@min(a.x, @min(b.x, c.x))));
    var max_x: i32 = @intFromFloat(@ceil(@max(a.x, @max(b.x, c.x))));
    var min_y: i32 = @intFromFloat(@floor(@min(a.y, @min(b.y, c.y))));
    var max_y: i32 = @intFromFloat(@ceil(@max(a.y, @max(b.y, c.y))));
    min_x = @max(min_x, 0);
    min_y = @max(min_y, 0);
    max_x = @min(max_x, fw - 1);
    max_y = @min(max_y, fh - 1);

    var y: i32 = min_y;
    while (y <= max_y) : (y += 1) {
        var x: i32 = min_x;
        while (x <= max_x) : (x += 1) {
            const px = @as(f32, @floatFromInt(x)) + 0.5;
            const py = @as(f32, @floatFromInt(y)) + 0.5;

            const w0 = edge(b.x, b.y, c.x, c.y, px, py) / area;
            const w1 = edge(c.x, c.y, a.x, a.y, px, py) / area;
            const w2 = edge(a.x, a.y, b.x, b.y, px, py) / area;
            if (w0 < 0 or w1 < 0 or w2 < 0) continue;

            const z = w0 * a.z + w1 * b.z + w2 * c.z;
            const idx = @as(usize, @intCast(y)) * @as(usize, fb.width()) + @as(usize, @intCast(x));
            if (z < fb.depth[idx]) {
                fb.depth[idx] = z;
                fb.setPixel(x, y, color);
            }
        }
    }
}

fn sample(tex: image.Image(.rgb), u: f32, v: f32) Color {
    const uu = std.math.clamp(u, 0.0, 1.0);
    const vv = std.math.clamp(v, 0.0, 1.0);
    const tw: f32 = @floatFromInt(tex.width);
    const th: f32 = @floatFromInt(tex.height);
    var tx: u32 = @intFromFloat(uu * (tw - 1.0));
    var ty: u32 = @intFromFloat(vv * (th - 1.0));
    if (tx >= tex.width) tx = tex.width - 1;
    if (ty >= tex.height) ty = tex.height - 1;
    return tex.pixels[ty * tex.width + tx];
}

fn shade(c: Color, intensity: f32) Color {
    return .{
        .r = shadeChannel(c.r, intensity),
        .g = shadeChannel(c.g, intensity),
        .b = shadeChannel(c.b, intensity),
    };
}

fn shadeChannel(ch: u8, intensity: f32) u8 {
    const v = @as(f32, @floatFromInt(ch)) * intensity;
    return @intFromFloat(std.math.clamp(v, 0.0, 255.0));
}

pub fn triangleTextured(fb: *Framebuffer, a: TexVert, b: TexVert, c: TexVert, tex: image.Image(.rgb), intensity: f32) void {
    const area = edge(a.x, a.y, b.x, b.y, c.x, c.y);
    if (area == 0) return;

    const fw: i32 = @intCast(fb.width());
    const fh: i32 = @intCast(fb.height());
    var min_x: i32 = @intFromFloat(@floor(@min(a.x, @min(b.x, c.x))));
    var max_x: i32 = @intFromFloat(@ceil(@max(a.x, @max(b.x, c.x))));
    var min_y: i32 = @intFromFloat(@floor(@min(a.y, @min(b.y, c.y))));
    var max_y: i32 = @intFromFloat(@ceil(@max(a.y, @max(b.y, c.y))));
    min_x = @max(min_x, 0);
    min_y = @max(min_y, 0);
    max_x = @min(max_x, fw - 1);
    max_y = @min(max_y, fh - 1);

    var y: i32 = min_y;
    while (y <= max_y) : (y += 1) {
        var x: i32 = min_x;
        while (x <= max_x) : (x += 1) {
            const px = @as(f32, @floatFromInt(x)) + 0.5;
            const py = @as(f32, @floatFromInt(y)) + 0.5;

            const w0 = edge(b.x, b.y, c.x, c.y, px, py) / area;
            const w1 = edge(c.x, c.y, a.x, a.y, px, py) / area;
            const w2 = edge(a.x, a.y, b.x, b.y, px, py) / area;
            if (w0 < 0 or w1 < 0 or w2 < 0) continue;

            const z = w0 * a.z + w1 * b.z + w2 * c.z;
            const idx = @as(usize, @intCast(y)) * @as(usize, fb.width()) + @as(usize, @intCast(x));
            if (z >= fb.depth[idx]) continue;

            const iw = w0 * a.inv_w + w1 * b.inv_w + w2 * c.inv_w;
            const u = (w0 * a.u * a.inv_w + w1 * b.u * b.inv_w + w2 * c.u * c.inv_w) / iw;
            const v = (w0 * a.v * a.inv_w + w1 * b.v * b.inv_w + w2 * c.v * c.inv_w) / iw;

            fb.depth[idx] = z;
            fb.setPixel(x, y, shade(sample(tex, u, v), intensity));
        }
    }
}

pub fn project(v: Vertex, mvp: Mat4, w: f32, h: f32) ?TexVert {
    const clip = mvp.mulVec4(v.pos.toVec4(1.0));
    if (clip.w() <= 0) return null;
    const inv_w = 1.0 / clip.w();
    return .{
        .x = (clip.x() * inv_w * 0.5 + 0.5) * w,
        .y = (1.0 - (clip.y() * inv_w * 0.5 + 0.5)) * h,
        .z = clip.z() * inv_w,
        .inv_w = inv_w,
        .u = v.uv.x(),
        .v = v.uv.y(),
    };
}

pub fn drawMesh(
    fb: *Framebuffer,
    mesh: Mesh,
    model: Mat4,
    vp: Mat4,
    tex: image.Image(.rgb),
    light_dir: Vec3,
    ambient: f32,
) void {
    const mvp = vp.mul(model);
    const w: f32 = @floatFromInt(fb.width());
    const h: f32 = @floatFromInt(fb.height());
    
    var tri: usize = 0;
    while (tri < mesh.indices.len) : (tri += 3) {
        const v0 = mesh.vertices[mesh.indices[tri + 0]];
        const v1 = mesh.vertices[mesh.indices[tri + 1]];
        const v2 = mesh.vertices[mesh.indices[tri + 2]];

        const n = model.mulVec4(v0.normal.toVec4(0)).xyz().normalize();
        const diffuse = @max(0.0, n.dot(light_dir));
        const intensity = ambient + (1.0 - ambient) * diffuse;

        const a = project(v0, mvp, w, h) orelse continue;
        const b = project(v1, mvp, w, h) orelse continue;
        const c = project(v2, mvp, w, h) orelse continue;

        triangleTextured(fb, a, b, c, tex, intensity);
    }
}

test "line draws both endpoints" {
    var fb = try Framebuffer.init(std.testing.allocator, 16, 16);
    defer fb.deinit();
    fb.clear(.{ .r = 0, .g = 0, .b = 0 });
 
    line(&fb, 2, 2, 10, 6, .{ .r = 255, .g = 255, .b = 255 });
 
    try std.testing.expectEqual(@as(u8, 255), fb.color.at(2, 2).r);
    try std.testing.expectEqual(@as(u8, 255), fb.color.at(10, 6).r);
}
 
test "triangle fills interior and respects depth" {
    var fb = try Framebuffer.init(std.testing.allocator, 8, 8);
    defer fb.deinit();
    fb.clear(.{ .r = 0, .g = 0, .b = 0 });
 
    triangle(&fb, .{ .x = 1, .y = 1, .z = 0 }, .{ .x = 6, .y = 1, .z = 0 }, .{ .x = 1, .y = 6, .z = 0 }, .{ .r = 255, .g = 0, .b = 0 });
    try std.testing.expectEqual(@as(u8, 255), fb.color.at(2, 2).r);
 
    triangle(&fb, .{ .x = 1, .y = 1, .z = 0.5 }, .{ .x = 6, .y = 1, .z = 0.5 }, .{ .x = 1, .y = 6, .z = 0.5 }, .{ .r = 0, .g = 0, .b = 255 });
    try std.testing.expectEqual(@as(u8, 255), fb.color.at(2, 2).r);
    try std.testing.expectEqual(@as(u8, 0), fb.color.at(2, 2).b);
}
 
test "sample reads texel" {
    var tex = try image.Image(.rgb).init(std.testing.allocator, 2, 2);
    defer tex.deinit();
    tex.at(0, 0).* = .{ .r = 10, .g = 0, .b = 0 };
    tex.at(1, 1).* = .{ .r = 40, .g = 0, .b = 0 };
    try std.testing.expectEqual(@as(u8, 10), sample(tex, 0.0, 0.0).r);
    try std.testing.expectEqual(@as(u8, 40), sample(tex, 1.0, 1.0).r);
}
