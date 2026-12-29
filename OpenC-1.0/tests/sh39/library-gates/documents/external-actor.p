import system.file;
import system.io;
import system.memory;
import system.process;
import system.task;
import system.text;

external(c, "CreateFileW") unsafe usize actor_open(ptr const byte name, u32 access, u32 sharing, ptr byte security, u32 disposition, u32 flags, usize template_handle);
external(c, "CloseHandle") unsafe i32 actor_close(usize handle);

i32 main() {
    if process.argument_count() != 3 { return 64; }
    text operation = process.argument(0); text program = process.argument(1); text script = process.argument(2);
    text[2] arguments = {"script", script}; usize count = 0; if script != "" { count = 2; }
    text[1] variables = {""}; task.Task child;
    status launched = task.start(program, arguments[..count], "", variables[..0], 120000, 1048576, 268435456, out child); if !launched.ok { return 1; } scope task.close(child);
    memory.Bytes chunk; status allocated = memory.allocate(65536, out chunk); if !allocated.ok { return 2; } scope memory.bytes_destroy(chunk);
    text observed = ""; bool acted = false; usize locked = 0; i32 code = 0;
    while true {
        usize received; status read = task.read_chunk(child, false, chunk, out received); if !read.ok { return 3; }
        if received != 0 {
            usize size = chunk.length; chunk.length = received; text part; status decoded = text.decode_utf8(chunk, out part); chunk.length = size;
            if !decoded.ok { return 4; } observed = text.concat(observed, part); io.print(part);
        }
        usize diagnostic; status errors = task.read_chunk(child, true, chunk, out diagnostic); if !errors.ok { return 5; }
        if diagnostic != 0 { status written = io.write_chunk(chunk, diagnostic, true); if !written.ok { return 6; } }
        if !acted && text.byte_length(observed) >= 6 {
            if observed != "READY\n" { return 7; }
            if operation == "external-writer-lock" {
                memory.Bytes wide; status encoded = text.encode_utf16("external.txt", true, out wide); if !encoded.ok { return 8; }
                unsafe { locked = actor_open(wide.data, 1073741824, 1, null, 3, 128, 0); } memory.bytes_destroy(wide);
                if locked == 0 || locked == ~cast(usize, 0) { return 9; }
            } else if operation == "external-delete-conflict" { status removed = file.remove("external.txt"); if !removed.ok { return 10; } }
            else if operation == "external-invalid-utf8" {
                memory.Bytes invalid; status created = memory.allocate(1, out invalid); if !created.ok { return 11; }
                status stored = memory.set_byte(invalid, 0, 255); if !stored.ok { memory.bytes_destroy(invalid); return 12; }
                unsafe { status changed = file.write_bytes("external.txt", invalid.data, 1); memory.bytes_destroy(invalid); if !changed.ok { return 13; } }
            } else {
                text replacement = "omega"; if operation == "external-create-conflict" { replacement = "foreign"; } if operation == "external-cancel" { replacement = "after!"; }
                status changed = file.write_text("external.txt", replacement); if !changed.ok { return 14; }
            }
            memory.Bytes input; status input_encoded = text.encode_utf8("go\n", out input); if !input_encoded.ok { return 15; }
            status sent = task.write_chunk(child, input, input.length); memory.bytes_destroy(input); if !sent.ok { return 16; }
            status ended = task.end_input(child); if !ended.ok { return 17; } acted = true;
        }
        task.State state; status advanced = task.poll(child, 5, out state); if !advanced.ok { return 18; }
        if state.finished { code = state.exit_code; break; }
    }
    if locked != 0 { unsafe { actor_close(locked); } }
    if !acted { return 19; } return code;
}
