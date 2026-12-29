import system.io;
import system.memory;
import system.process;
import system.text;

unsafe usize sh39_release_inflate_digit(u8 value) {
    if value >= 48 && value <= 57 { return cast(usize, value - 48); }
    if value >= 97 && value <= 102 { return cast(usize, value - 87); } return 256;
}

unsafe i32 main() {
    if process.argument_count() != 2 { return 64; }
    text root = process.argument(0); text output = process.argument(1);
    text inventory_path = sh39_library_join(root, "tests/sh39/release-automation/inflate-inventory.json");
    DBuffer inventory = sh39_library_read(inventory_path, 131072); ptr byte inventory_owner = reinterpret(ptr byte, &inventory); scope d_buffer_destroy_owner(inventory_owner);
    bool admitted = inventory.ok && sh39_library_hash(inventory_path, "5e0a401e1a994ff5ffd9fb55197b928c84d9687a051b4d8feb93646188a8bb7f") && sh39_library_mkdir(output);
    DBuffer stream_hash = d_buffer_create(65); DBuffer inflate_hash = d_buffer_create(65);
    text stream_path = sh39_library_join(root, "compiler/selfhost/source/sh39_release_stream.p");
    text inflate_path = sh39_library_join(root, "compiler/selfhost/source/sh39_release_inflate.p");
    admitted = cli_workflow_sha256(stream_path, stream_hash) && cli_workflow_sha256(inflate_path, inflate_hash) && admitted;
    DBuffer report = d_buffer_create(131072); ptr byte report_owner = reinterpret(ptr byte, &report); scope d_buffer_destroy_owner(report_owner);
    d_put(report, "{\"schema\":\"openc.sh39.release_inflate_component.v1\",\"scope\":\"raw-bounded-DEFLATE-stored-fixed-dynamic-not-ZIP-policy-or-hosted-qualification\",\"foreign_runtime_invoked\":false,\"admitted\":"); native_put_bool(report, admitted);
    d_put(report, ",\"cases\":["); JsonState state = JsonState{cursor = 0, failed = false}; text rows = sh39_library_raw(d_buffer_text(inventory), "rows"); usize count = 0; usize passed = 0;
    while !state.failed {
        text row = sh39_library_next(rows, state); if row == "" { break; }
        if count != 0 { d_put_byte(report, 44); }
        text name = sh39_library_field(row, "name"); text archive = sh39_library_field(row, "path");
        bool expected = sh39_library_raw(row, "expected") == "true"; bool ready = admitted;
        usize compressed = sh39_json_integer(row, "compressed"); usize offset = sh39_json_integer(row, "offset");
        DBuffer label = d_buffer_create(80); d_put(label, "member-"); d_put_usize(label, count); text target = sh39_library_join(output, d_buffer_text(label)); d_buffer_destroy(label);
        text filename = "";
        if archive == "" {
            text hex = sh39_library_field(row, "hex"); usize hex_length = text.byte_length(hex); compressed = hex_length / 2; offset = 0;
            DBuffer raw = d_buffer_create(compressed + 1); ready = ready && (hex_length % 2) == 0; usize cursor = 0;
            while ready && cursor < hex_length {
                usize high = sh39_release_inflate_digit(byte_at_or_zero(hex, cursor)); usize low = sh39_release_inflate_digit(byte_at_or_zero(hex, cursor + 1));
                if high > 15 || low > 15 { ready = false; break; } d_put_byte(raw, cast(u8, high * 16 + low)); cursor = cursor + 2;
            }
            filename = text.concat(target, ".deflate");
            if ready && raw.ok { status written = sh39_release_file_write_new(filename, raw.data, raw.length); ready = written.ok; } else { ready = false; }
            d_buffer_destroy(raw);
        } else {
            filename = sh39_release_input(root, archive); ready = ready && sh39_library_hash(filename, sh39_library_field(row, "archive_sha256"));
        }
        bool complete = false;
        if ready {
            text digest; status decoded = sh39_release_unpack_slice(filename, offset, compressed, sh39_json_integer(row, "bytes"), sh39_json_integer(row, "method"), sh39_json_integer(row, "crc32"), target, out digest);
            if expected {
                if decoded.ok {
                    usize actual_size; text actual_hash; status read = sh39_release_file_hash(target, 67108864, out actual_size, out actual_hash);
                    if read.ok {
                        bool verified = digest == sh39_library_field(row, "sha256") && actual_hash == digest && actual_size == sh39_json_integer(row, "bytes");
                        text refused_hash; status refused = sh39_release_unpack_slice(filename, offset, compressed, actual_size, sh39_json_integer(row, "method"), sh39_json_integer(row, "crc32"), target, out refused_hash);
                        text hash_only; status checked = sh39_release_unpack_slice(filename, offset, compressed, actual_size, sh39_json_integer(row, "method"), sh39_json_integer(row, "crc32"), "", out hash_only);
                        if checked.ok { complete = verified && refused.code == 2 && hash_only == digest; }
                    }
                }
            } else { complete = decoded.code == 2 && sh39_library_attributes(target) == 4294967295; }
        }
        d_put(report, "{\"name\":"); sh39_host_json(report, name); d_put(report, ",\"expected_accept\":"); native_put_bool(report, expected);
        d_put(report, ",\"status\":"); sh39_put_status(report, complete); d_put_byte(report, 125); count = count + 1; if complete { passed = passed + 1; }
        if count > 79 { state.failed = true; break; }
    }
    bool immutable = sh39_library_hash(stream_path, d_buffer_text(stream_hash)) && sh39_library_hash(inflate_path, d_buffer_text(inflate_hash));
    d_buffer_destroy(stream_hash); d_buffer_destroy(inflate_hash);
    immutable = immutable && sh39_library_hash(inventory_path, "5e0a401e1a994ff5ffd9fb55197b928c84d9687a051b4d8feb93646188a8bb7f");
    bool all_complete = admitted && !state.failed && count == 79 && passed == 79 && immutable && report.ok;
    d_put(report, "],\"required\":79,\"passed\":"); d_put_usize(report, passed); d_put(report, ",\"source_unchanged\":"); native_put_bool(report, immutable);
    d_put(report, ",\"status\":"); sh39_put_status(report, all_complete); d_put(report, "}\n");
    bool report_written = sh39_library_write(sh39_library_join(output, "report.json"), report); io.print(d_buffer_text(report)); if all_complete && report_written { return 0; } return 1;
}
