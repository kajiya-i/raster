const std = @import("std");
const raster = @import("raster");
const image = @import("image");
const window_mod = @import("window.zig");

const math = raster.math;
const Vec3 = math.Vec3;
const Mat4 = math.Mat4;
const Framebuffer = raster.Framebuffer;
const Mesh = raster.Mesh;
const Transform = raster.Transform;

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

fn loadQoiRgb(io: std.Io, allocator: std.mem.Allocator, path: []const u8) !image.Image(.rgb) {
    const file = try std.Io.Dir.cwd().openFile(io, path, .{});
    defer file.close(io);

    const size: usize = @intCast(try file.length(io));
    const data = try allocator.alloc(u8, size);
    defer allocator.free(data);
    _ = try file.readPositionalAll(io, data, 0);

    var rgba = try image.decodeQoi(allocator, data);
    defer rgba.deinit();

    var rgb = try image.Image(.rgb).init(allocator, rgba.width, rgba.height);
    errdefer rgb.deinit();
    for (rgba.pixels, 0..) |px, i| {
        rgb.pixels[i] = .{ .r = px.r, .g = px.g, .b = px.b };
    }
    return rgb;
}

fn loadTexture(io: std.Io, allocator: std.mem.Allocator, path: ?[]const u8) !image.Image(.rgb) {
    if (path) |p| {
        return loadQoiRgb(io, allocator, p) catch |err| {
            std.debug.print("failed to load {s}: {any}; using checker\n", .{ p, err });
            return makeChecker(allocator, 256, 8);
        };
    }
    return makeChecker(allocator, 256, 8);
}

const Object = struct {
    transform: Transform,
    spin: f32,
};

fn renderScene(
    fb: *Framebuffer,
    mesh: Mesh,
    tex: image.Image(.rgb),
    objects: []const Object,
    global_x: f32,
    global_y: f32,
) void {
    fb.clear(raster.rgb(15, 15, 25));

    const w: f32 = @floatFromInt(fb.width());
    const h: f32 = @floatFromInt(fb.height());

    const view = Mat4.lookAt(math.vec3(0, 1.5, 9), math.vec3(0, 0, 0), math.vec3(0, 1, 0));
    const proj = Mat4.perspective(math.radians(60), w / h, 0.1, 100.0);
    const vp = proj.mul(view);

    const global = Mat4.rotationY(global_y).mul(Mat4.rotationX(global_x));

    const light_dir = math.vec3(0.4, 0.9, 0.5).normalize();
    const ambient: f32 = 0.25;

    for (objects) |obj| {
        const model = global.mul(obj.transform.matrix());
        raster.draw.drawMesh(fb, mesh, model, vp, tex, light_dir, ambient);
    }
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const args = try init.minimal.args.toSlice(init.arena.allocator());

    const width: u32 = 640;
    const height: u32 = 480;

    var fb = try Framebuffer.init(gpa, width, height);
    defer fb.deinit();

    var cube = try Mesh.cube(gpa);
    defer cube.deinit();

    const tex_path: ?[]const u8 = if (args.len >= 2) args[1] else null;
    var tex = try loadTexture(io, gpa, tex_path);
    defer tex.deinit();

    var objects = [_]Object{
        .{ .transform = .{ .position = math.vec3(-3, 0, 0), .scale = math.vec3(0.8, 0.8, 0.8) }, .spin = 0.7 },
        .{ .transform = .{ .position = math.vec3(0, 0, 0) }, .spin = 1.0},
        .{ .transform = .{ .position = math.vec3(3, 0, 0), .scale = math.vec3(1.2, 1.2, 1.2) }, .spin = 1.4 },
    };

    var win = try window_mod.Window.init("raster software renderer", width, height);
    defer win.deinit();

    var global_x: f32 = math.radians(15);
    var global_y: f32 = 0;
    var auto_spin = true;
    const speed: f32 = 0.04;

    while (true) {
        const input = win.pollInput();
        if (input.quit) break;
        if (input.toggle_pause) auto_spin = !auto_spin;

        if (input.left) global_y -= speed;
        if (input.right) global_y += speed;
        if (input.up) global_x -= speed;
        if (input.down) global_x += speed;

        if (auto_spin) {
            for (&objects) |*obj| {
                obj.transform.rotation.v[1] += obj.spin * 0.02;
            }
        }

        renderScene(&fb, cube, tex, &objects, global_x, global_y);
        win.present(fb);
        win.delay(16);
    }
}
