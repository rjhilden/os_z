const fb: [*]u8 = @ptrFromInt(0x000B8000);

export fn framebufferWriteCell(i: usize, char: u8, fg: u8, bg: u8) void {
    fb[i] = char;
    fb[i + 1] = ((fg & 0x0F) << 4) | bg;
}

export fn main() void {
    framebufferWriteCell(0, 'A', 2, 8);
}
