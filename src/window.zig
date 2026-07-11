const std = @import("std");
const raster = @import("raster");
const Framebuffer = raster.Framebuffer;

const c = @cImport({
    @cDefine("SDL_MAIN_HANDLED", "1");
    @cInclude("SDL3/SDL.h");
});

pub const Input = struct {
    quit: bool = false,
    left: bool = false,
    right: bool = false,
    up: bool = false,
    down: bool = false,
    toggle_pause: bool = false,
};

pub const Window = struct {
    window: *c.SDL_Window,
    renderer: *c.SDL_Renderer,
    texture: *c.SDL_Texture,
    w: c_int,
    h: c_int,

    pub fn init(title: [*:0]const u8, w: u32, h: u32) !Window {
        if (!c.SDL_Init(c.SDL_INIT_VIDEO)) {
            std.debug.print("SDL_Init failed: {s}\n", .{c.SDL_GetError()});
            return error.SdlInit;
        }
        errdefer c.SDL_Quit();

        const win = c.SDL_CreateWindow(title, @intCast(w), @intCast(h), 0) orelse {
            std.debug.print("SDL_CreateWindow failed: {s}\n", .{c.SDL_GetError()});
            return error.SdlWindow;
        };
        errdefer c.SDL_DestroyWindow(win);

        const ren = c.SDL_CreateRenderer(win, null) orelse {
            std.debug.print("SDL_CreateRenderer failed: {s}\n", .{c.SDL_GetError()});
            return error.SdlRenderer;
        };
        errdefer c.SDL_DestroyRenderer(ren);

        const tex = c.SDL_CreateTexture(
            ren,
            c.SDL_PIXELFORMAT_RGB24,
            c.SDL_TEXTUREACCESS_STREAMING,
            @intCast(w),
            @intCast(h),
        ) orelse {
            std.debug.print("SDL_CreateTexture failed: {s}\n", .{c.SDL_GetError()});
            return error.SdlTexture;
        };

        return .{
            .window = win,
            .renderer = ren,
            .texture = tex,
            .w = @intCast(w),
            .h = @intCast(h),
        };
    }

    pub fn deinit(self: *Window) void {
        c.SDL_DestroyTexture(self.texture);
        c.SDL_DestroyRenderer(self.renderer);
        c.SDL_DestroyWindow(self.window);
        c.SDL_Quit();
    }

    pub fn present(self: *Window, fb: Framebuffer) void {
        const pitch: c_int = self.w * 3;
        _ = c.SDL_UpdateTexture(self.texture, null, @ptrCast(fb.color.pixels.ptr), pitch);
        _ = c.SDL_RenderClear(self.renderer);
        _ = c.SDL_RenderTexture(self.renderer, self.texture, null, null);
        _ = c.SDL_RenderPresent(self.renderer);
    }

    pub fn pollInput (self: *Window) Input {
        _ = self;
        var input = Input{};

        var ev: c.SDL_Event = undefined;
        while (c.SDL_PollEvent(&ev)) {
            if (ev.type == c.SDL_EVENT_QUIT) {
                input.quit = true;
            } else if (ev.type == c.SDL_EVENT_KEY_DOWN) {
                if (!ev.key.repeat and ev.key.scancode == c.SDL_SCANCODE_SPACE) {
                    input.toggle_pause = true;
                }
            }
        }

        const keys = c.SDL_GetKeyboardState(null);
        input.left = keys[c.SDL_SCANCODE_LEFT] or keys[c.SDL_SCANCODE_A];
        input.right = keys[c.SDL_SCANCODE_RIGHT] or keys[c.SDL_SCANCODE_D];
        input.up = keys[c.SDL_SCANCODE_UP] or keys[c.SDL_SCANCODE_W];
        input.down = keys[c.SDL_SCANCODE_DOWN] or keys[c.SDL_SCANCODE_S];

        return input;
    }

    pub fn delay(self: *Window, ms: u32) void {
        _ = self;
        c.SDL_Delay(ms);
    }
};
