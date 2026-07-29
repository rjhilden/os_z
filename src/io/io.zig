comptime {
    _ = framebuffer.color_text_mode;
}

/// Namespace for memory-mapped framebuffer IO
pub const framebuffer = struct {
    /// Namespace containing types and functions for color text mode
    pub const color_text_mode = struct {
        pub const BUFFER: [*]volatile u8 = @ptrFromInt(0x000b8000);

        /// The width of the screen in cells
        /// Note that each cell is two bytes wide
        pub const SCREEN_WIDTH = 80;
        /// The height of the screen in cells
        pub const SCREEN_HEIGHT = 25;

        pub const COMMAND_PORT: u16 = 0x03d4;
        pub const DATA_PORT: u16 = 0x03d5;

        pub const HIGH_BYTE_COMMAND: u8 = 0x0e;
        pub const LOW_BYTE_COMMAND: u8 = 0x0f;

        // zig fmt: off
        /// The standard 16 colors of the color text buffer
        pub const Color = enum(u4) {
            // This order of definition must be retained,
            // each variant's int representation is used in IO
            black,      blue,           green,          cyan,
            red,        magenta,        brown,          light_grey,
            dark_grey,  light_blue,     light_green,    light_cyan,
            light_red,  light_magenta,  light_brown,    white,
        };
        // zig fmt: on

        /// A pair of colors, foreground and background
        pub const ColorPair = packed struct(u8) {
            /// The color of the character
            fg: Color,
            /// The color of the cell
            bg: Color,

            // according to little os book, the fg color should be in MSB.
            // but that means that the character is bg and the cell is fg.
            // which is stupid.
            // still not sure if i am still somehow messing up the bit manipulation,
            // but using a packed struct is a surefire way to not mess it up,
            // so it seems weird.

            pub fn toByte(self: ColorPair) u8 {
                return @bitCast(self);
            }
        };

        /// Coordinates for a cell on the screen
        pub const Coordinates = struct {
            row: u8 = 0,
            col: u8 = 0,
        };

        /// Writes byte to port
        pub inline fn outb(port: u16, data: u8) void {
            asm volatile (
                \\outb %[data], %[port]
                :
                : [data] "{al}" (data),
                  [port] "{dx}" (port),
            );
        }

        /// Reads byte from port
        pub inline fn inb(port: u16) u8 {
            return asm volatile (
                \\in %[port], %[ret]
                : [ret] "={al}" (-> u8),
                : [port] "{dx}" (port),
            );
        }

        /// Moves the cursor to a given index
        pub fn moveCursorIndex(pos: u16) void {
            // zig's bit-shift and truncation semantics make bit masking redundant
            outb(COMMAND_PORT, HIGH_BYTE_COMMAND);
            outb(DATA_PORT, @truncate(pos >> 8));
            outb(COMMAND_PORT, LOW_BYTE_COMMAND);
            outb(DATA_PORT, @truncate(pos));
        }

        /// Moves the cursor to a given row and column
        pub fn moveCursorCoordinates(coords: Coordinates) void {
            @call(.always_inline, moveCursorIndex, .{(coords.row * SCREEN_WIDTH + coords.col) * 2});
        }

        /// Moves the cursor to the start of the next line
        pub fn moveCursorNextLine() void {
            // const coords = findCursorCoordinates();
            // moveCursorCoordinates(.{ .row = coords.row + 1 });
            // if (true) return;
            // TODO: this is scuffed because the coordinate functions are busted
            var i = findCursorIndex();
            if (i % (SCREEN_WIDTH * 2) == 0) {
                moveCursorIndex(i + SCREEN_WIDTH * 2);
                return;
            }

            while (i % (SCREEN_WIDTH * 2) > 0) : (i += 1) {}
            // i += SCREEN_WIDTH - i % SCREEN_WIDTH;
            moveCursorIndex(i);
        }

        /// Returns the cursor's position as a raw byte index
        pub fn findCursorIndex() u16 {
            outb(COMMAND_PORT, HIGH_BYTE_COMMAND);
            const high = inb(DATA_PORT);
            outb(COMMAND_PORT, LOW_BYTE_COMMAND);
            const low = inb(DATA_PORT);

            return (@as(u16, high) << 8) | low;
        }

        // TODO: this is busted
        /// Returns the cursor's position as coordinates
        pub fn findCursorCoordinates() Coordinates {
            const pos = findCursorIndex() / 2;
            return .{
                .row = @intCast(pos / SCREEN_WIDTH),
                .col = @intCast(pos % SCREEN_WIDTH),
            };
        }

        /// Writes char at given index with specified fg and bg color,
        /// does not move the cursor
        inline fn writeCellRaw(index: usize, char: u8, colors: ColorPair) void {
            BUFFER[index] = char;
            BUFFER[index + 1] = colors.toByte();
        }

        /// Writes a character with a given pair of colors,
        /// automatically advancing the cursor
        pub fn writeCharColors(char: u8, colors: ColorPair) void {
            writeCellRaw(findCursorIndex(), char, colors);
        }

        /// Writes a character at the index in white text on black background,
        /// does not move the cursor
        pub fn writeCharAt(i: usize, char: u8) void {
            writeCellRaw(i, char, .{ .fg = .white, .bg = .black });
        }

        /// Writes a character in white text on black background,
        /// automatically advancing the cursor
        pub fn writeChar(char: u8) void {
            const i = findCursorIndex();
            writeCellRaw(i, char, .{ .fg = .white, .bg = .black });
            moveCursorIndex(i + 2);
        }

        /// Writes a slice of characters starting at given index
        inline fn writeSliceRaw(index: usize, data: []const u8, colors: ColorPair) void {
            var i = index;
            for (data) |char| {
                writeCellRaw(i, char, colors);
                i += 2;
            }
        }

        /// Writes a slice of characters with a given pair of colors,
        /// automatically advancing the cursor
        pub fn writeSliceColors(data: []const u8, colors: ColorPair) void {
            const pos = findCursorIndex();
            writeSliceRaw(pos, data, colors);
            moveCursorIndex(@truncate(pos + data.len * 2));
            // for (data) |byte| {
            //     // we use pos * 2 as the index because each cell is two bytes
            //     writeCellRaw(pos * 2, byte, colors);
            //     pos += 1;
            //     moveCursorIndex(pos);
            // }
        }

        /// Writes a slice of characters in white text on black background,
        /// automatically advancing the cursor
        pub fn writeSlice(data: []const u8) void {
            writeSliceColors(data, .{ .fg = .white, .bg = .black });
        }

        /// Writes a slice of characters in white text on black background,
        /// then advances cursor to the start of the next line
        pub fn writeLine(data: []const u8) void {
            writeSliceColors(data, .{ .fg = .white, .bg = .black });
            moveCursorNextLine();
        }

        /// Clears the screen to a given color
        pub fn clearScreen(color: Color) void {
            const buf = " " ** SCREEN_WIDTH;

            moveCursorIndex(0);
            for (0..SCREEN_HEIGHT) |_| {
                @call(.always_inline, writeSliceColors, .{ buf, ColorPair{ .fg = color, .bg = color } });
            }
            moveCursorIndex(0);
        }

        /// Scrolls the screen down
        /// At the moment, the clipped-off top row is lost
        pub fn scrollScreenDown() void {
            // TODO: this function is busted and i believe it might be due to lack of buffering and synchronization
            //       rather than any logic errors
            for (0..SCREEN_HEIGHT - 1) |i| {
                const dst: [*]volatile u8 = BUFFER + (i * SCREEN_WIDTH * 2);
                const src: [*]volatile u8 = BUFFER + ((i + 1) * SCREEN_WIDTH * 2);
                @memcpy(dst[0 .. SCREEN_WIDTH * 2], src);
            }

            const black = ColorPair{ .fg = .black, .bg = .black };
            const clear_cell: u16 = (@as(u16, ' ') << 8) | black.toByte();
            const dst: [*]volatile u16 = @as([*]volatile u16, @ptrCast(@alignCast(BUFFER))) + ((SCREEN_HEIGHT - 1) * SCREEN_WIDTH);
            @memset(dst[0..SCREEN_WIDTH], clear_cell);
        }
    };
};
