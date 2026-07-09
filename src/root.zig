//! Library root: re-exports the rasterizer's public modules.

/// Linear-algebra primitives (vectors and 4x4 matrices).
pub const math = @import("math.zig");
 
const framebuffer = @import("framebuffer.zig");
pub const Framebuffer = framebuffer.Framebuffer;
pub const Color = framebuffer.Color;
pub const rgb = framebuffer.rgb;
 
pub const draw = @import("draw.zig");
 
test {
    @import("std").testing.refAllDecls(@This());
    _ = math;
    _ = framebuffer;
    _ = draw;
}
