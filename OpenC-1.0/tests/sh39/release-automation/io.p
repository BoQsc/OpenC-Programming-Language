import system.io;
import system.memory;
import system.process;
import system.text;

unsafe i32 main() {
    if process.argument_count() != 2 { return 64; } text root = process.argument(0); text output = process.argument(1);
    text filename = sh39_library_join(root, "tests/sh39/release-automation/io-inventory.json"); DBuffer manifest = sh39_library_read(filename, 65536);
    ptr byte manifest_owner = reinterpret(ptr byte, &manifest); scope d_buffer_destroy_owner(manifest_owner);
    bool admitted = manifest.ok && sh39_library_hash(filename, "e1487eee8d01e595bcb946180545a970c11137cc848e504dbeb6087d917f4452") && sh39_library_mkdir(output);
    text source_path = sh39_library_join(root, "compiler/selfhost/source/sh39_release_io.p"); DBuffer source_hash = d_buffer_create(65); admitted = cli_workflow_sha256(source_path, source_hash) && admitted;
    DBuffer report = d_buffer_create(65536); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_io_component.v1\",\"implementation_language\":\"OpenC\",\"foreign_runtime_invoked\":false,\"scope\":\"local-streaming-file-and-digest-not-HTTP-or-publication\",\"admitted\":"); native_put_bool(report, admitted);
    d_put(report, ",\"cases\":["); JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(d_buffer_text(manifest), "rows"); usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; } if count != 0 { d_put_byte(report, 44); }
        usize length = sh39_json_integer(row, "bytes"); usize chunk = sh39_json_integer(row, "chunk"); text expected = sh39_library_field(row, "sha256");
        ptr byte data = memory.alloc(length + 1); bool ready = admitted && data != null && length <= 2097153 && chunk > 0;
        if ready {
            usize cursor = 0; while cursor < length { *(data + cursor) = cast_unchecked(byte, cast(u8, cursor % 256)); cursor = cursor + 1; }
            if sh39_library_field(row, "kind") == "abc" { *(data + 0) = cast(byte, 97); *(data + 1) = cast(byte, 98); *(data + 2) = cast(byte, 99); }
        }
        Sh39ReleaseHash hash = sh39_release_hash_create(); DBuffer incremental = d_buffer_create(65); bool hash_ok = ready && hash.ok; usize offset = 0;
        while hash_ok && offset < length { usize amount = length - offset; if amount > chunk { amount = chunk; } hash_ok = sh39_release_hash_update(hash, data + offset, amount); offset = offset + amount; }
        hash_ok = hash_ok && sh39_release_hash_finish(hash, incremental) && d_buffer_text(incremental) == expected &&
            !sh39_release_hash_finish(hash, incremental) && !sh39_release_hash_update(hash, data, 0);
        sh39_release_hash_destroy_owner(reinterpret(ptr byte, &hash)); d_buffer_destroy(incremental);
        DBuffer label = d_buffer_create(64); d_put(label, "vector-"); d_put_usize(label, count); d_put(label, "-世界.bin"); text path = sh39_library_join(output, d_buffer_text(label)); d_buffer_destroy(label);
        bool disk_ok = false; bool limit_ok = false; bool unchanged = false; bool copy_ok = false;
        if ready {
            status file_written = sh39_release_file_write_new(path, data, length);
            if file_written.ok {
                usize measured; text actual; status read = sh39_release_file_hash(path, length, out measured, out actual);
                if read.ok { disk_ok = measured == length && actual == expected; }
                usize rejected_size; text rejected_hash; usize bound = 0; if length != 0 { bound = length - 1; }
                status rejected = sh39_release_file_hash(path, bound, out rejected_size, out rejected_hash); limit_ok = rejected.code == 2; if length == 0 { limit_ok = rejected.ok; }
                status overwrite = sh39_release_file_write_new(path, data, length);
                if overwrite.code == 2 {
                    usize final_size; text final_hash; status final_read = sh39_release_file_hash(path, length, out final_size, out final_hash);
                    if final_read.ok { unchanged = final_size == length && final_hash == expected; }
                }
                text copy_path = text.concat(path, ".copy"); usize copy_size; text copy_hash;
                status copied = sh39_release_file_copy_new(path, copy_path, length, out copy_size, out copy_hash);
                if copied.ok {
                    bool matches = copy_size == length && copy_hash == expected; usize refused_size; text refused_hash;
                    status refused = sh39_release_file_copy_new(path, copy_path, length, out refused_size, out refused_hash); copy_ok = matches && refused.code == 2;
                }
            }
        }
        if data != null { memory.free(data); }
        bool case_complete = hash_ok && disk_ok && limit_ok && unchanged && copy_ok; d_put(report, "{\"bytes\":"); d_put_usize(report, length);
        d_put(report, ",\"incremental_sha\":"); native_put_bool(report, hash_ok); d_put(report, ",\"file_sha\":"); native_put_bool(report, disk_ok);
        d_put(report, ",\"byte_bound\":"); native_put_bool(report, limit_ok); d_put(report, ",\"existing_file_unchanged\":"); native_put_bool(report, unchanged); d_put(report, ",\"copy_verified_and_not_overwritten\":"); native_put_bool(report, copy_ok);
        d_put(report, ",\"status\":"); sh39_put_status(report, case_complete); d_put_byte(report, 125); count = count + 1; if case_complete { passed = passed + 1; } if count > 10 { state.failed = true; break; }
    }
    usize missing_size; text missing_hash; status missing = sh39_release_file_hash(sh39_library_join(output, "absent.bin"), 1, out missing_size, out missing_hash);
    usize directory_size; text directory_hash; status directory = sh39_release_file_hash(output, 1, out directory_size, out directory_hash);
    bool negatives = missing.code == 2 && directory.code == 2; bool immutable = sh39_library_hash(source_path, d_buffer_text(source_hash)) && sh39_library_hash(filename, "e1487eee8d01e595bcb946180545a970c11137cc848e504dbeb6087d917f4452"); d_buffer_destroy(source_hash);
    bool complete = admitted && !state.failed && count == 10 && passed == 10 && negatives && immutable && report.ok;
    d_put(report, "],\"required\":10,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"missing_and_directory_rejected\":"); native_put_bool(report, negatives);
    d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable); d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put(report, "}\n");
    bool written = sh39_library_write(sh39_library_join(output, "report.json"), report); io.print(d_buffer_text(report)); if complete && written { return 0; } return 1;
}
