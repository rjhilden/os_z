const std = @import("std");

const io = @import("io");
const fb = io.frame_buffer.color_text_mode;
const sp = io.serial_port;

pub const panic = std.debug.FullPanic(kpanic);

fn kpanic(msg: []const u8, _: ?usize) noreturn {
    _ = msg;
    fb.clearScreen(.red);
    while (true) {}
}

export fn kmain() noreturn {
    fb.clearScreen(.black);
    fb.writeSlice("Hello, world!");
    fb.writeSlice(" I am having fun!");
    fb.moveCursorNextLine();
    fb.writeLine("The line below is 80 characters wide, just like the screen!");
    fb.writeLine("-" ** 80);
    // fb.moveCursorCoordinates(.{ .row = 1 });
    fb.moveCursorNextLine();
    fb.writeLine("Here is a pretty line:");
    fb.moveCursorNextLine();

    for (0..10) |_| {
        fb.writeChar('\\');
        // var coords = fb.findCursorCoordinates();
        // coords.row += 1;
        // fb.moveCursorCoordinates(coords);
        const i = fb.findCursorIndex();
        fb.moveCursorIndex(i + fb.SCREEN_WIDTH * 2);
    }
    fb.moveCursorNextLine();

    fb.writeChar('%');
    // fb.moveCursorCoordinates(.{ .row = 0, .col = 2 });

    // fb.scrollScreenDown();
    // fb.moveCursorNextLine();

    const com = sp.COM1_BASE;
    sp.initCom(com);
    sp.writeChar(com, '*');
    sp.writeSlice(com, "I am printing to the terminal!!!");

    while (true) {}
}
