const std = @import("std");

const io = @import("io");
const fb = io.frame_buffer.color_text_mode;
const sp = io.serial_port;

var serial: sp.SerialPort = undefined;

export fn kmain() noreturn {
    serial = .initWithDefaults(sp.COM1_BASE);
    serial.writeSlice("Helloooo!!\n");
    serial.writeSlice("I am writing to the terminal!!!\n");

    fb.clearScreen(.black);
    fb.moveCursorIndex(0);
    fb.writeSlice("Hello, world!");
    fb.writeSlice(" I am having fun!");
    fb.moveCursorNextLine();
    fb.writeLine("The line below is 80 characters wide, just like the screen!");
    fb.writeLine("-" ** 80);
    fb.moveCursorNextLine();
    fb.writeLine("Here is a pretty line:");
    fb.moveCursorNextLine();

    for (0..10) |_| {
        fb.writeChar('\\');
        var coords = fb.findCursorCoordinates();
        coords.row += 1;
        fb.moveCursorCoordinates(coords);
    }
    fb.moveCursorNextLine();

    fb.writeLine("If there's more than one % below, coordinates are messed up.");
    const c = fb.findCursorCoordinates();
    fb.writeChar('%');
    fb.moveCursorCoordinates(c);
    fb.writeChar('%');

    // fb.moveCursorNextLine();
    // fb.scrollScreenDown();

    while (true) {}
}

pub const panic = std.debug.FullPanic(kpanic);
fn kpanic(msg: []const u8, _: ?usize) noreturn {
    serial.writeChar('\n');
    serial.writeSlice("!!!  ---  KERNEL  PANIC!  ---  !!!");
    serial.writeChar('\n');
    serial.writeChar('\n');
    serial.writeSlice(msg);

    fb.moveCursorIndex(0);
    fb.clearScreen(.red);
    fb.writeSlice(panic_art);
    while (true) {}
}

// I have to use concatenation here because real multiline strings append newlines
const panic_art =
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                 BUMMER!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!                          " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                     \\_____/                        \\______________/            " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                           _______________________________                      " ++
    "                          /                               \\                     " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                " ++
    "                                                                                ";
