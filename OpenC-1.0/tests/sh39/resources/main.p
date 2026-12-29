import system.io;
import system.process;

unsafe i32 main() {
    if !sh39_resources_codec_tests() { io.error("resource codec fixtures failed\n"); return 1; }
    io.println("PASS: seven SH-28 byte-exact compressor vectors, malformed streams, base64 literal");
    if process.argument_count() == 1 {
        if !sh39_assets_fixture_tests(process.argument(0)) { io.error("asset pixel fixtures failed\n"); return 1; }
        io.println("PASS: all 40 PNG masters, pixel SHA-256, bounds, packed lengths");
    } else if process.argument_count() != 0 { return 2; }
    return 0;
}
