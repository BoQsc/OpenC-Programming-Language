import system.io;
import system.memory;
import system.process;
import system.text;
import system.numeric;
import system.utility;
import system.data;

status decode_input(text operation, text line, out Bytes result) {
    if operation == "hex" { return utility.hex_decode(line, out result); }
    return utility.base64_decode(line, out result);
}

struct ArrayBox { u32[2] values; }
struct NestedBox { ArrayBox first; ArrayBox second; }

u32 mutate_array(ref u32[2] values) { values[0] = 99; return 0; }
u32 observe_array(u32[2] values, u32 ignored) { values[1] = 77; return values[0]; }
ArrayBox return_box(ArrayBox value) { return value; }
status publish_box(ref const ArrayBox source, out ArrayBox result) { result = source; return status{code = 0}; }
void print_box(ArrayBox value) { io.print(value.values[0]); io.println(""); }
status choose_status(bool success) { if success { return status{code = 0}; } return status{code = 3}; }
usize observed_bytes_length(ref const Bytes value) { return value.length; }
void mutate_scalar(ref u32 value) { value = 31; }

i32 cleanup_once() {
    Bytes scratch; status scratch_created = memory.allocate(1048576, out scratch); if !scratch_created.ok { return 6; } scope memory.bytes_destroy(scratch);
    f64 number; status parsed = numeric.parse_f64("1.25", out number); if !parsed.ok { return 1; }
    text formatted; status written = numeric.format_f64(number, out formatted); if !written.ok { return 2; }
    Bytes bytes; status decoded = utility.base64_decode("YWJj", out bytes); if !decoded.ok { return 3; } scope memory.bytes_destroy(bytes);
    Bytes digest; status hashed = utility.sha256(bytes, out digest); if !hashed.ok { return 4; } scope memory.bytes_destroy(digest);
    Bytes random; status generated = utility.random_bytes(32, out random); if !generated.ok { return 5; } scope memory.bytes_destroy(random);
    return 0;
}
i32 utility_batch_run(ref const data.TextList arguments) {
    text operation = utility_batch_argument(arguments, 0);
    if operation == "reference-arguments" {
        Bytes bytes; status allocated = memory.allocate(8, out bytes); if !allocated.ok { return 1; } scope memory.bytes_destroy(bytes);
        if bytes.length != 8 || observed_bytes_length(bytes) != 8 { return 2; }
        status stored = memory.set_byte(bytes, 0, 7); if !stored.ok { return 3; }
        u8 first; status read = memory.byte_at(bytes, 0, out first); if !read.ok || first != 7 { return 4; }
        u32 value = 7; mutate_scalar(value); if value != 31 { return 5; }
        io.println("reference-arguments-ok"); return 0;
    }
    if operation == "status-reuse" {
        usize index = 0;
        while index < 64 { bool expected = index % 2 == 0; status chosen = choose_status(expected); if chosen.ok != expected { return 1; } index = index + 1; }
        io.println("status-reuse-ok"); return 0;
    }
    if operation == "json-invalid-reuse" {
text[18] invalid = {"", "01", "1.", "1e+", "NaN", "[1,]", "{\"a\":1,}", "{\"a\":}", "true false", "\"\\uD800\"", "\"\\uDC00\"", "\"\\uD800\\u0041\"", "\"\\x20\"", "[", "{a:1}", "+1", "\"line\nraw\"", "\"\\u00xz\""};
usize index = 0;
while index < 18 { data.JsonDocument rejected; status parsed = data.json_parse(invalid[index], 128, 16, 8, out rejected); if parsed.ok { data.json_destroy(rejected); io.print(index); return 1; } if parsed.code != 3 { io.print(parsed.code); return 2; } index = index + 1; }
data.JsonDocument duplicate; status duplicated = data.json_parse("{\"a\":1,\"\\u0061\":2}", 128, 16, 8, out duplicate); if duplicated.ok { data.json_destroy(duplicate); return 3; } if duplicated.code != 7 { return 4; }
data.JsonDocument deep; status depth = data.json_parse("[[0]]", 64, 16, 1, out deep); if depth.ok { data.json_destroy(deep); return 5; } if depth.code != 2 { return 6; }
data.JsonDocument limited; status limit = data.json_parse("[1,2]", 64, 2, 8, out limited); if limit.ok { data.json_destroy(limited); return 7; } if limit.code != 2 { return 8; }
io.println("invalid rejected");

        return 0;
    }
    if operation == "array-loads" {
        u32[64] values = {7,7,7,7,7,7,7,7,
            7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,
            7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,
            7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,
            7,7,7,7,7,7,7,7};
        usize index = 0; u32 last = 0;
        while index < 9000 { last = values[0]; index = index + 1; }
        if last != 7 { return 1; } io.println("array-loads-ok"); return 0;
    }
    if operation == "array-snapshots" {
        u32[2] values = {7,8}; u32[2] copied = values;
        u32 observed = observe_array(values, mutate_array(values));
        if observed != 7 || values[0] != 99 || values[1] != 8 || copied[0] != 7 || copied[1] != 8 { return 1; }
        ArrayBox original = ArrayBox{values = copied}; ArrayBox independent = original;
        NestedBox nested = NestedBox{first = original, second = independent}; NestedBox saved = nested;
        original.values[0] = 10; nested.first.values[0] = 20;
        if independent.values[0] != 7 || saved.first.values[0] != 7 || saved.second.values[0] != 7 { return 2; }
        ArrayBox returned = return_box(independent); returned.values[0] = 30;
        if independent.values[0] != 7 { return 3; }
        ArrayBox output; status published = publish_box(independent, out output); if !published.ok { return 4; }
        independent.values[0] = 40; if output.values[0] != 7 { return 5; }
        io.println("array-snapshots-ok"); return 0;
    }
    if operation == "array-aliases" {
        u32[2] values = {7,8}; u32[] view = values[..]; u32[2] replacement = {9,10};
        values = replacement; if view[0] != 9 || view[1] != 10 { return 1; }
        values = values; if view[0] != 9 || view[1] != 10 { return 2; }
        u32[] first = values[..1]; u32[] second = values[1..]; second[0] = first[0];
        if values[1] != 9 || view[1] != 9 { return 3; }
        io.println("array-aliases-ok"); return 0;
    }
    if operation == "array-optionals" {
        u32[2] values = {7,8}; ArrayBox original = ArrayBox{values = values};
        optional ArrayBox current = original; optional ArrayBox saved = current;
        current = none; original.values[0] = 99;
        if !saved.present { return 1; } if saved.value.values[0] != 7 { return 2; }
        usize index = 0;
        while index < 256 { current = original; if !current.present { return 3; } if current.value.values[0] != 99 { return 4; } current = none; index = index + 1; }
        io.println("array-optionals-ok"); return 0;
    }
    if operation == "optional-array-shape" {
        u32[2] values = {7,8}; optional u32[2] present = values;
        values[0] = 99; if !present.present { return 1; } if present.value[0] != 7 || present.value[1] != 8 { return 2; }
        u32[2] snapshot = present.value; snapshot[0] = 31; if present.value[0] != 7 { return 3; }
        present = none; if present.present { return 4; }
        io.println("optional-array-shape-ok"); return 0;
    }
    if operation == "array-cleanup" {
        u32[2] values = {7,8}; ArrayBox original = ArrayBox{values = values}; scope print_box(original);
        original.values[0] = 99; io.println("before"); return 0;
    }
    if operation == "clock" {
        utility.Instant start = utility.monotonic();
        utility.WallTime wall; status observed = utility.wall_time(out wall); if !observed.ok { return 1; }
        utility.Deadline immediate; status created = utility.deadline(0, out immediate); if !created.ok || !utility.expired(immediate) || utility.remaining(immediate) != 0 { return 2; }
        utility.Deadline future; status future_created = utility.deadline(30000, out future); if !future_created.ok || utility.expired(future) || utility.remaining(future) > 30000 { return 3; }
        utility.Deadline invalid; status rejected = utility.deadline(utility.deadline_limit_ms() + 1, out invalid); if rejected.code != 2 { return 4; }
        status denied_sleep = utility.sleep(utility.sleep_limit_ms() + 1); if denied_sleep.code != 2 { return 5; }
        status slept = utility.sleep(25); if !slept.ok { return 6; }
        u64 duration; status measured = utility.elapsed(start, out duration); if !measured.ok || duration < 10 || duration > 10000 { return 7; }
        utility.Instant invalid_start = utility.Instant{milliseconds = 18446744073709551615};
        u64 absent; status invalid_elapsed = utility.elapsed(invalid_start, out absent); if invalid_elapsed.code != 2 { return 8; }
        io.print(wall.unix_milliseconds); io.println(""); return 0;
    }
    if operation == "random" {
        Bytes first; status generated = utility.random_bytes(4096, out first); if !generated.ok { return 1; } scope memory.bytes_destroy(first);
        Bytes second; status generated_second = utility.random_bytes(4096, out second); if !generated_second.ok { return 2; } scope memory.bytes_destroy(second);
        text first_hex; status first_encoded = utility.hex_encode(first, out first_hex); if !first_encoded.ok { return 3; }
        text second_hex; status second_encoded = utility.hex_encode(second, out second_hex); if !second_encoded.ok || first_hex == second_hex { return 4; }
        Bytes empty; status empty_generated = utility.random_bytes(0, out empty); if !empty_generated.ok { return 5; } scope memory.bytes_destroy(empty); if empty.length != 0 { return 5; }
        Bytes absent; status rejected = utility.random_bytes(utility.byte_limit() + 1, out absent); if rejected.ok { memory.bytes_destroy(absent); return 6; } if rejected.code != 2 { return 6; }
        io.println(first_hex); io.println(second_hex); return 0;
    }
    if operation == "limits" {
        Bytes bytes; status allocated = memory.allocate(utility.byte_limit() + 1, out bytes); if !allocated.ok { return 1; } scope memory.bytes_destroy(bytes);
        text hex; status hex_rejected = utility.hex_encode(bytes, out hex); if hex_rejected.code != 2 { return 2; }
        text base; status base_rejected = utility.base64_encode(bytes, out base); if base_rejected.code != 2 { return 3; }
        Bytes digest; status sha_rejected = utility.sha256(bytes, out digest); if sha_rejected.ok { memory.bytes_destroy(digest); return 4; } if sha_rejected.code != 2 { return 4; }
        memory.clear(bytes);
        text oversized; status oversized_created = text.decode_utf8(bytes, out oversized); if !oversized_created.ok { return 5; }
        Bytes decoded_hex; status decoded_hex_rejected = utility.hex_decode(oversized, out decoded_hex); if decoded_hex_rejected.ok { memory.bytes_destroy(decoded_hex); return 6; } if decoded_hex_rejected.code != 2 { return 6; }
        Bytes decoded_base; status decoded_base_rejected = utility.base64_decode(oversized, out decoded_base); if decoded_base_rejected.ok { memory.bytes_destroy(decoded_base); return 7; } if decoded_base_rejected.code != 2 { return 7; }
        Bytes zero; status zero_created = memory.allocate(1, out zero); if !zero_created.ok { return 8; } scope memory.bytes_destroy(zero); memory.clear(zero);
        text zero_text; status zero_decoded = text.decode_utf8(zero, out zero_text); if !zero_decoded.ok { return 9; }
        f64 invalid_number; status number_rejected = numeric.parse_f64(text.concat("1", zero_text), out invalid_number); if number_rejected.code != 1 { return 10; }
        Bytes invalid_hex; status nul_hex_rejected = utility.hex_decode(text.concat("0", zero_text), out invalid_hex); if nul_hex_rejected.ok { memory.bytes_destroy(invalid_hex); return 11; } if nul_hex_rejected.code != 1 { return 11; }
        Bytes invalid_base; status nul_base_rejected = utility.base64_decode(text.concat("AAA", zero_text), out invalid_base); if nul_base_rejected.ok { memory.bytes_destroy(invalid_base); return 12; } if nul_base_rejected.code != 1 { return 12; }
        io.println("limits-ok"); return 0;
    }
    if operation == "cleanup" {
        usize index = 0;
        while index < 64 {
            i32 cleaned = cleanup_once(); if cleaned != 0 { return cleaned; } index = index + 1;
        }
        io.println("cleanup-ok"); return 0;
    }
    usize argument_index = 1;
    while argument_index < data.list_count(arguments) {
        text line = utility_batch_argument(arguments, argument_index); argument_index = argument_index + 1;
        if operation == "parse" {
            f64 number; status parsed = numeric.parse_f64(line, out number); io.print(parsed.code);
            if parsed.ok { u64 bits; unsafe { bits = reinterpret(u64, number); } io.print(":"); io.print(bits); }
            io.println("");
        } else if operation == "format" {
            u64 bits; status parsed = text.parse_u64(line, out bits); if !parsed.ok { return 11; }
            f64 number; unsafe { number = reinterpret(f64, bits); }
            text formatted; status converted = numeric.format_f64(number, out formatted); io.print(converted.code);
            if converted.ok {
                io.print(":"); io.print(formatted);
                f64 again; status reparsed = numeric.parse_f64(formatted, out again); if !reparsed.ok { return 12; }
                u64 roundtrip; unsafe { roundtrip = reinterpret(u64, again); } io.print(":"); io.print(roundtrip);
            }
            io.println("");
        } else if operation == "hex" || operation == "base64" {
            Bytes decoded; status converted = decode_input(operation, line, out decoded);
            io.print(converted.code);
            if converted.ok { text encoded; status written = utility.hex_encode(decoded, out encoded); if !written.ok { memory.bytes_destroy(decoded); return 13; } io.print(":"); io.print(encoded); memory.bytes_destroy(decoded); }
            io.println("");
        } else if operation == "vectors" {
            Bytes bytes; status decoded = utility.hex_decode(line, out bytes); if !decoded.ok { return 14; } scope memory.bytes_destroy(bytes);
            text hex; status encoded = utility.hex_encode(bytes, out hex); if !encoded.ok { return 15; } io.print(hex); io.print(":");
            text base; status base_encoded = utility.base64_encode(bytes, out base); if !base_encoded.ok { return 16; } io.print(base); io.print(":");
            Bytes restored; status base_decoded = utility.base64_decode(base, out restored); if !base_decoded.ok { return 17; } scope memory.bytes_destroy(restored);
            text restored_hex; status restored_encoded = utility.hex_encode(restored, out restored_hex); if !restored_encoded.ok || restored_hex != hex { return 18; }
            Bytes digest; status hashed = utility.sha256(bytes, out digest); if !hashed.ok { return 19; } scope memory.bytes_destroy(digest);
            text digest_hex; status digest_encoded = utility.hex_encode(digest, out digest_hex); if !digest_encoded.ok { return 20; } io.println(digest_hex);
        } else { return 21; }
    }
    return 0;
}

text utility_batch_argument(ref const data.TextList arguments, usize index) {
    text value; status read = data.list_at(arguments, index, out value); if !read.ok { return ""; } return value;
}

i32 main() {
    data.TextList arguments; status created = data.text_list(4096, 1048576, out arguments); if !created.ok { return 90; } scope data.list_destroy(arguments);
    status first = data.list_append(arguments, process.argument(0)); if !first.ok { return 91; }
    while true {
        text line; status read = io.read_line(out line); if read.code == 1 { break; } if !read.ok { return 92; }
        status added = data.list_append(arguments, line); if !added.ok { return 93; }
    }
    return utility_batch_run(arguments);
}
