//! Library root: re-exports the rasterizer's public modules.

/// Linear-algebra primitives (vectors and 4x4 matrices).
pub const math = @import("math.zig");

test {
    @import("std").testing.refAllDecls(@This());
    _ = math;
}
