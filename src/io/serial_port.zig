//! Serial port IO
//! https://wiki.osdev.org/Serial_Ports

const io = @import("io.zig");

comptime {
    if (@import("builtin").mode == .Debug) @import("std").testing.refAllDecls(@This());
}

/// Base address for the COM1 serial port
pub const COM1_BASE = 0x03f8;

/// When sent to a com's line command port, sets it to read the high 8 bits from the command port first, then the low 8 bits follow.
pub const LINE_ENABLE_DLAB = 0x80;

/// A single serial communication port with methods for writing to.
/// Initialize with SerialPort.initWithDefaults(base) unless you want to manually configure it.
pub const SerialPort = struct {
    base: u16,

    /// Get the data port relative to its base port
    pub fn dataPort(self: SerialPort) u16 {
        return self.base;
    }
    /// Get the fifo command port relative to its base port
    pub fn fifoCommandPort(self: SerialPort) u16 {
        return self.base + 2;
    }
    /// Get the line command port relative to its base port
    pub fn lineCommandPort(self: SerialPort) u16 {
        return self.base + 3;
    }
    /// Get the modem command port relative to its base port
    pub fn modemCommandPort(self: SerialPort) u16 {
        return self.base + 4;
    }
    /// Get the line status port relative to its base port
    pub fn lineStatusPort(self: SerialPort) u16 {
        return self.base + 5;
    }

    /// Initializes com with default values, ready to write to
    pub fn initWithDefaults(base: u16) SerialPort {
        const serial = SerialPort{ .base = base };
        serial.configureBaudRate(2);
        serial.configureLine(.{});
        serial.configureBuffer(.{});
        return serial;
    }

    /// Sets the data transfer speed. By default, serial ports use a speed of 115_200 bits/s.
    /// The divisor argument is used to divide that default speed.
    pub fn configureBaudRate(self: SerialPort, divisor: u16) void {
        io.outb(lineCommandPort(self), LINE_ENABLE_DLAB);
        io.outb(dataPort(self), @truncate(divisor >> 8));
        io.outb(dataPort(self), @truncate(divisor));
    }

    /// Configures a serial port line by sending the config to its command port
    pub fn configureLine(self: SerialPort, config: LineConfiguration) void {
        io.outb(lineCommandPort(self), config.asByte());
    }

    /// Configures a serial port fifo buffer by sending the config to its buffer command port
    pub fn configureBuffer(self: SerialPort, config: BufferConfiguration) void {
        io.outb(fifoCommandPort(self), config.asByte());
    }

    /// Returns whether the com's transmit FIFO queue is empty
    pub fn isTransmitFifoEmpty(self: SerialPort) bool {
        const status: LineStatus = @bitCast(io.inb(lineStatusPort(self)));
        return status.transmitter_buffer_empty;
    }

    /// Blocks until the com queue is clear, then writes the character to its data port
    pub fn writeChar(self: SerialPort, char: u8) void {
        while (!isTransmitFifoEmpty(self)) {}
        io.outb(dataPort(self), char);
    }

    /// Writes a slice of characters to the com's data port
    pub fn writeSlice(self: SerialPort, data: []const u8) void {
        for (data) |char| {
            self.writeChar(char);
        }
    }
};

/// A packed struct representation of a configuration byte for a serial port line.
/// Default value is 0x03: length of 8 bits, no parity bit, one stop bit, break control and DLAB disabled.
pub const LineConfiguration = packed struct(u8) {
    /// Selects the length of the data
    data_length: u2 = 0b11,
    /// The number of stop bits to use
    stop_bits: u1 = 0,
    /// The number of parity bits to use
    parity_bits: u3 = 0,
    /// Enable break control
    break_control: bool = false,
    /// Enable DLAB
    dlab: bool = false,

    /// Helper to cast to a byte without requiring external type inference
    pub inline fn asByte(self: LineConfiguration) u8 {
        return @bitCast(self);
    }
};

/// A packed struct representation of a status byte from a serial port line.
pub const LineStatus = packed struct(u8) {
    /// Set if there is data that can be read
    data_ready: bool,
    /// Set if there has been data lost
    overrun_error: bool,
    /// Set if there was an error in the transmission as detected by parity
    parity_error: bool,
    /// Set if a stop bit was missing
    framing_error: bool,
    /// Set if there was a break in data input
    break_indicator: bool,
    /// Set if the transmission buffer is empty (data can be sent)
    transmitter_buffer_empty: bool,
    /// Set if the transmitter is not doing anything
    transmitter_empty: bool,
    /// Set if there is an error with a word in the input buffer
    impending_error: bool,
};

/// A packed struct representation of a configuration byte for a serial port buffer.
/// Default value is 0xC7: FIFO enabled, clears both receiver and transmission queues, uses 14 byte queue size
///     URL reference: https://en.wikibooks.org/wiki/Serial_Programming/8250_UART_Programming (FIFO Control Register)
pub const BufferConfiguration = packed struct(u8) {
    /// Enable the buffer
    enabled: bool = true,
    /// Clear the receiver queue
    clear_receiver: bool = true,
    /// Clear the transmitter queue
    clear_transmitter: bool = true,
    /// Selects the DMA (direct memory access) mode, can usually be ignored
    dma_select: u1 = 0,
    /// Reserved padding
    _: bool = false,
    /// Selects the size of the buffers
    buffer_size: u1 = 0,
    /// Selects the size of the queue before an interrupt is triggered
    trigger_level: u2 = 0b11,

    /// Helper to cast to a byte without requiring external type inference
    pub inline fn asByte(self: BufferConfiguration) u8 {
        return @bitCast(self);
    }
};

/// A packed struct representation of a configuration byte for a serial port modem.
/// Default value: 0x03: enables Data Terminal Ready and Request to Send
pub const ModemConfiguration = packed struct(u8) {
    /// Enable the Data Terminal Ready pin
    data_terminal_ready: bool = true,
    /// Enable the Request to Send pin
    request_to_send: bool = true,
    /// Enable auxiliary output 1, unused
    output1: bool = false,
    /// Enable auxiliary output 2, used for receiving interrupts
    output2: bool = false,
    /// Enable loopback mode for debugging
    loopback: bool = false,
    /// Enable autoflow control
    autoflow_control: bool = false,
    /// Reserved padding
    _: u2 = 0,

    /// Helper to cast to a byte without requiring external type inference
    pub inline fn asByte(self: ModemConfiguration) u8 {
        return @bitCast(self);
    }
};
