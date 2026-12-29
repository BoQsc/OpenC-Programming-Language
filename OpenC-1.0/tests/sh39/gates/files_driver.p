import system.io;
import system.memory;
import system.path;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() == 2 && process.argument(0) == "--enumerate" {
        Sh39FilesHost enumerator = sh39_files_host(); ptr byte enum_owner = reinterpret(ptr byte, &enumerator); scope sh39_files_host_destroy(enum_owner);
        ptr byte data = memory.alloc(592); scope memory.free(data); ptr byte pattern = sh28_platform_utf16(path.join(process.argument(1), "*")); scope memory.free(pattern);
        usize handle = sh39_files_os(enumerator, 2, sh39_files_word(pattern), sh39_files_word(data), 0, 0, 0, 0, 0, 0); io.print("find="); io.print(handle); io.println("");
        usize iteration = 0;
        while iteration < 4 {
            DBuffer found_name = d_buffer_create(4096); bool decoded = sh39_files_find_name(enumerator, data, found_name);
            io.print("decoded="); io.print(decoded); io.print(" name="); io.print(d_buffer_text(found_name)); io.println(""); d_buffer_destroy(found_name);
            if sh39_files_os(enumerator, 3, handle, sh39_files_word(data), 0, 0, 0, 0, 0, 0) == 0 { break; } iteration = iteration + 1;
        }
        sh39_files_os(enumerator, 4, handle, 0, 0, 0, 0, 0, 0, 0); return 0;
    }
    if process.argument_count() == 3 && process.argument(0) == "--independent" {
        Sh39FilesHost host = sh39_files_host(); ptr byte host_owner = reinterpret(ptr byte, &host); scope sh39_files_host_destroy(host_owner);
        if !host.ok { return 10; } io.println("independent host ready");
        DBuffer probe_report = d_buffer_create(1048576); ptr byte probe_owner = reinterpret(ptr byte, &probe_report); scope d_buffer_destroy_owner(probe_owner);
        usize count = 0; usize residue = 0;
        bool one = sh39_files_check_one(host, process.argument(1), "selected.txt", process.argument(2), probe_report, count, residue);
        io.print("independent one="); io.print(one); io.println("");
        probe_report.length = 0; bool checked = sh39_files_independent(host, process.argument(1), process.argument(2), probe_report);
        io.print(d_buffer_text(probe_report)); io.println(""); if checked { return 0; } return 11;
    }
    if process.argument_count() == 0 {
        if sh39_files_count(true) != 19 || sh39_files_count(false) != 21 { return 1; }
        usize group = 0;
        while group < 2 {
            bool legacy = group == 0; usize index = 0;
            while index < sh39_files_count(legacy) {
                if sh39_files_name(legacy, index) == "" || text.byte_length(sh39_files_fixture_sha256(legacy, index)) != 64 || sh39_files_expected(legacy, index) == "" { return 2; }
                usize previous = 0; while previous < index { if sh39_files_name(legacy, previous) == sh39_files_name(legacy, index) { return 3; } previous = previous + 1; }
                index = index + 1;
            }
            if sh39_files_name(legacy, index) != "" { return 4; } group = group + 1;
        }
        io.println("files-inventory PASS 19/21"); return 0;
    }
    if process.argument_count() != 4 { return 64; }
    DBuffer report = d_buffer_create(4194304); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    bool passed = sh39_filesystem_gate(process.argument(0), process.argument(1), process.argument(2), process.argument(3), report);
    if passed { io.println("files-gate PASS"); return 0; } io.println("files-gate FAIL/BLOCKED"); return 1;
}
