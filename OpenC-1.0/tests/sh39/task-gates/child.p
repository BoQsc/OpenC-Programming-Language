import system.file;
import system.io;
import system.memory;
import system.process;
import system.text;
external(c, "GetTickCount64") unsafe u64 ticks();
i32 main() {
    text operation = process.argument(0);
    if operation == "exit" { return 7; }
    if operation == "hang" { unsafe { u64 started = ticks(); while ticks() - started < 15000 { } } return 99; }
    if operation == "memory" {
        Bytes bytes; status allocated = memory.allocate(50331648, out bytes); if !allocated.ok { return 11; }
        scope memory.bytes_destroy(bytes); memory.clear(bytes); io.println("memory-unbounded"); return 0;
    }
    if operation == "flood" { usize index = 0; while index < 8192 { io.print("abcdefghijklmnopqrstuvwxyz012345"); index = index + 1; } return 0; }
    if operation == "limits" { io.print("12345678"); io.error("ABCDEFGH"); return 0; }
    if operation == "arguments" {
        usize index = 1; while index < process.argument_count() { io.print("["); io.print(process.argument(index)); io.println("]"); index = index + 1; }
        io.println(process.current_directory()); text value; status found = process.environment("OPENCTEST", out value);
        if !found.ok { return 10; } io.println(value); return 0;
    }
    if operation == "prompt" {
        io.print("READY>"); io.error("ERR>"); text answer; status read = io.read_line(out answer); if !read.ok { return 12; }
        io.print("reply:"); io.println(answer); io.error("done\n"); return 7;
    }
    if operation == "producer" {
        io.println("first"); io.error("producer-error\n");
        unsafe {
            u64 started = ticks();
            while true {
                DirectoryEntry entry; status observed = file.info(process.argument(1), out entry); if observed.ok { break; }
                if ticks() - started > 10000 { return 90; }
            }
        }
        io.println("second"); return 0;
    }
    if operation == "consumer" {
        text first; status read = io.read_line(out first); if !read.ok || first != "first" { return 91; }
        status marked = file.write_text(process.argument(1), "consumer-read-before-producer-exit"); if !marked.ok { return 92; }
        io.print("seen:"); io.println(first); io.error("consumer-error\n");
        text second; status second_read = io.read_line(out second); if !second_read.ok { return 93; }
        io.print("seen:"); io.println(second); return 0;
    }
    if operation == "echo" {
        Bytes buffer; status allocated = memory.allocate(4096, out buffer); if !allocated.ok { return 13; }
        scope memory.bytes_destroy(buffer);
        while true { usize count; status read = io.read_chunk(buffer, out count); if !read.ok { return 14; } if count == 0 { break; }
            status written = io.write_chunk(buffer, count, false); if !written.ok { return 15; } }
        return 0;
    }
    return 2;
}

