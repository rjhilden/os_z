pub const frame_buffer = @import("frame_buffer.zig");
pub const serial_port = @import("serial_port.zig");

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
