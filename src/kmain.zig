const io = @import("io");
const fb = io.framebuffer.color_text_mode;

export fn kmain() noreturn {
    fb.clearScreen(.black);
    fb.writeSlice("Hello, world!");
    fb.writeSlice(" I am having fun!");
    fb.moveCursorNextLine();
    fb.writeLine("We're doing a really long string so I can make sure I'm using the whole width of the screen!");
    // fb.moveCursorCoordinates(.{ .row = 1 });
    fb.moveCursorNextLine();
    fb.writeLine("Hi.");
    fb.moveCursorNextLine();
    fb.writeLine("Here is a pretty line:");
    fb.moveCursorNextLine();

    for (0..10) |_| {
        fb.writeChar('*');
        // var coords = fb.findCursorCoordinates();
        // coords.row += 1;
        // fb.moveCursorCoordinates(coords);
        const i = fb.findCursorIndex();
        fb.moveCursorIndex(i + fb.SCREEN_WIDTH * 2);
    }
    fb.moveCursorNextLine();

    fb.writeChar('%');
    fb.writeChar('%');

    // fb.scrollScreenDown();
    // fb.moveCursorNextLine();

    while (true) {}
}
