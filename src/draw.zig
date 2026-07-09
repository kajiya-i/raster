const fb_mod = @import("framebuffer.zig");
const Framebuffer = fb_mod.Framebuffer;
const Color = fb_mod.Color;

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

test "line draws both endpoints" {
    const std = @import("std");
    var fb = try Framebuffer.init(std.testing.allocator, 16, 16);
    defer fb.deinit();
    fb.clear(.{ .r = 0, .g = 0, .b = 0 });

    line(&fb, 2, 2, 10, 6, .{ .r = 255, .g = 255, .b = 255 });

    try std.testing.expectEqual(@as(u8, 255), fb.color.at(2, 2).r);
    try std.testing.expectEqual(@as(u8, 255), fb.color.at(10, 6).r);
}
