"""Exercise the source-authored SH-38 data module in native and CLI-script modes."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from windows_process_measure import run_measured

ROOT = Path(__file__).resolve().parents[2]
PREFIX = """import system.data;
import system.io;
import system.memory;
import system.text;
"""
CLEANUP = r'''i32 cleanup_once() {
data.TextBuilder builder; status created = data.builder(1048576, out builder); if !created.ok { return 1; } scope data.builder_destroy(builder);
status appended = data.append(builder, "payload"); if !appended.ok { return 2; }
data.TextList list; status listed = data.text_list(32, 1048576, out list); if !listed.ok { return 3; } scope data.list_destroy(list);
status list_added = data.list_append(list, "entry"); if !list_added.ok { return 4; }
data.JsonDocument document; status parsed = data.json_parse("{\"n\":1}", 1048576, 32, 8, out document); if !parsed.ok { return 5; } scope data.json_destroy(document);
data.JsonDocument invalid; status rejected = data.json_parse("{\"n\":", 1048576, 32, 8, out invalid); if rejected.ok { data.json_destroy(invalid); return 6; }
return 0;
}
'''
SCOPE_HELPERS = r'''resource ScopeMark { usize identifier; }
void scope_mark_destroy(own ScopeMark mark) { io.print("d"); io.print(mark.identifier); io.println(""); }
i32 scope_return(bool early) {
ScopeMark outer = ScopeMark{identifier = 7}; scope scope_mark_destroy(outer);
{ ScopeMark inner = ScopeMark{identifier = 8}; scope scope_mark_destroy(inner); if early { return 42; } }
return 0;
}
void scope_fault() {
ScopeMark inner = ScopeMark{identifier = 2}; scope scope_mark_destroy(inner);
i32[1] values = {7}; usize index = 1; io.print(values[index]);
}
'''
SCOPE_NAMES = {"scope-block-sentinel", "scope-loop-sentinel", "scope-return-sentinel", "scope-caller-unwind"}
ALLOCATION_PROBE = r'''import system.io;
unsafe i32 main() {
Sh28Session session = sh28_session_create(); if !session.valid { return 1; }
usize baseline_count = session.allocation_count; usize baseline_bytes = session.allocation_bytes;
usize iteration = 0;
while iteration < 12000 {
ptr byte allocation = sh28_allocate(session, 64); if allocation == null { return 2; }
if !sh28_release_allocation(session, resolution_pointer_encode(allocation)) { return 3; }
if session.allocation_count != baseline_count || session.allocation_bytes != baseline_bytes { return 4; }
iteration = iteration + 1;
}
ptr byte aligned_base = sh28_allocate(session, 128); if aligned_base == null { return 5; }
usize address = resolution_pointer_encode(aligned_base);
usize aligned = address + ((cast(usize, 64) - (address & cast(usize, 63))) & cast(usize, 63));
write_usize(session.allocation_views, (session.allocation_count - 1) * size_of(usize), aligned);
ptr byte tail = sh28_allocate(session, 8); if tail == null { return 6; }
if !sh28_release_allocation(session, aligned) || !sh28_release_allocation(session, resolution_pointer_encode(tail)) { return 7; }
ptr byte large = sh28_allocate(session, 16777216); if large == null { return 8; }
usize remaining = 33554432 - session.allocation_bytes;
ptr byte rest = sh28_allocate(session, remaining); if rest == null { return 9; }
ptr byte denied_byte = sh28_allocate(session, 1); if denied_byte != null || session.valid { return 10; }
if !sh28_release_allocation(session, resolution_pointer_encode(large)) || !sh28_release_allocation(session, resolution_pointer_encode(rest)) { return 11; }
session.valid = true;
ptr byte excessive = sh28_allocate(session, 16777217); if excessive != null || session.valid { return 12; } session.valid = true;
while session.allocation_count < 8192 { if sh28_allocate(session, 0) == null { return 13; } }
ptr byte denied_slot = sh28_allocate(session, 0); if denied_slot != null || session.valid { return 14; }
while session.allocation_count > baseline_count {
usize owned = read_usize(session.allocation_views, baseline_count * size_of(usize));
if !sh28_release_allocation(session, owned) { return 15; }
}
session.valid = true;
if session.allocation_bytes != baseline_bytes || session.allocation_count != baseline_count { return 16; }
sh28_session_destroy(session);
io.println("12000 releases; aligned compaction; 16MiB/32MiB/8192 caps preserved"); return 0;
}
'''
CASES = (
    ("builder", """data.TextBuilder builder;
status created = data.builder(32, out builder); if !created.ok { return 1; } scope data.builder_destroy(builder);
status first = data.append(builder, "Hello "); if !first.ok { return 2; }
status second = data.append(builder, "世界🙂"); if !second.ok { return 3; }
text result; status finished = data.finish(builder, out result); if !finished.ok { return 4; } io.println(result);
status last = data.append(builder, "!"); if !last.ok { return 5; }
io.println(result);
text updated; status updated_result = data.finish(builder, out updated); if !updated_result.ok { return 6; } io.println(updated);
""", "Hello 世界🙂\nHello 世界🙂\nHello 世界🙂!\n"),
    ("builder-limits", """data.TextBuilder builder;
status created = data.builder(3, out builder); if !created.ok { return 1; } scope data.builder_destroy(builder);
status first = data.append(builder, "ab"); if !first.ok { return 2; }
status rejected = data.append(builder, "cd"); if rejected.ok { return 3; } io.print(rejected.code); io.println("");
text result; status finished = data.finish(builder, out result); if !finished.ok { return 4; } io.println(result);
data.TextBuilder empty; status empty_created = data.builder(0, out empty); if !empty_created.ok { return 5; } scope data.builder_destroy(empty);
text empty_text; status empty_finished = data.finish(empty, out empty_text); if !empty_finished.ok || empty_text != "" { return 6; }
data.TextBuilder excessive; status denied = data.builder(1048577, out excessive); if denied.ok { data.builder_destroy(excessive); return 7; }
""", "2\nab\n"),
    ("list", """data.TextList list;
status created = data.text_list(3, 32, out list); if !created.ok { return 1; } scope data.list_destroy(list);
status first = data.list_append(list, ""); if !first.ok { return 2; }
status second = data.list_append(list, "世界"); if !second.ok { return 3; }
status third = data.list_append(list, "🙂"); if !third.ok { return 4; }
text value; status selected = data.list_at(list, 1, out value); if !selected.ok { return 5; } io.println(value);
text joined; status finished = data.list_finish(list, "|", 32, out joined); if !finished.ok { return 6; } io.println(joined);
status excessive = data.list_append(list, "x"); if excessive.ok { return 7; }
text absent; status invalid = data.list_at(list, 3, out absent); if invalid.ok { return 8; }
text limited; status too_small = data.list_finish(list, "|", 2, out limited); if too_small.ok { return 9; }
if data.list_count(list) != 3 { return 10; }
""", "世界\n|世界|🙂\n"),
    ("split", r'''data.TextList fields;
status split = data.list_split(",a,,b,", ",", 5, 2, out fields); if !split.ok { return 1; } scope data.list_destroy(fields);
if data.list_count(fields) != 5 { return 2; }
text joined; status combined = data.list_finish(fields, "|", 6, out joined); if !combined.ok { return 3; } io.println(joined);
data.TextList empty; status empty_split = data.list_split("", ",", 1, 0, out empty); if !empty_split.ok { return 4; } scope data.list_destroy(empty);
text only; status selected = data.list_at(empty, 0, out only); if !selected.ok { return 5; }
if data.list_count(empty) != 1 || only != "" { return 6; }
data.TextList absent; status no_match = data.list_split("plain", "longer delimiter", 1, 5, out absent); if !no_match.ok { return 7; } scope data.list_destroy(absent);
text original; status first = data.list_at(absent, 0, out original); if !first.ok { return 8; } if original != "plain" { return 9; }
data.TextList literal; status literal_split = data.list_split("a.b.", ".", 3, 2, out literal); if !literal_split.ok { return 10; } scope data.list_destroy(literal);
text dots; status dotted = data.list_finish(literal, "|", 4, out dots); if !dotted.ok { return 11; } io.println(dots);
''', '|a||b|\na|b|\n'),
    ("split-unicode", r'''data.TextList fields;
status split = data.list_split("🙂世界🙂🙂end🙂", "🙂", 5, 9, out fields); if !split.ok { return 1; } scope data.list_destroy(fields);
text joined; status combined = data.list_finish(fields, "|", 32, out joined); if !combined.ok { return 2; } io.println(joined);
data.TextList multi; status multi_split = data.list_split("one世界two世界", "世界", 3, 6, out multi); if !multi_split.ok { return 3; } scope data.list_destroy(multi);
text words; status combined_words = data.list_finish(multi, "|", 16, out words); if !combined_words.ok { return 4; } io.println(words);
memory.Bytes bytes; status allocated = memory.allocate(4, out bytes); if !allocated.ok { return 5; } scope memory.bytes_destroy(bytes);
u8[4] contents = {97,0,98,0}; usize index = 0;
while index < 4 { status stored = memory.set_byte(bytes, index, contents[index]); if !stored.ok { return 6; } index = index + 1; }
text source; status decoded = text.decode_utf8(bytes, out source); if !decoded.ok { return 7; }
text delimiter; status sliced = text.slice(source, 1, 2, out delimiter); if !sliced.ok { return 8; }
data.TextList zero; status zero_split = data.list_split(source, delimiter, 3, 2, out zero); if !zero_split.ok { return 9; } scope data.list_destroy(zero);
text zero_joined; status combined_zero = data.list_finish(zero, "|", 4, out zero_joined); if !combined_zero.ok { return 10; } io.println(zero_joined);
''', '|世界||end|\none|two|\na|b|\n'),
    ("split-overlap", r'''data.TextList first;
status first_split = data.list_split("ababa", "aba", 2, 2, out first); if !first_split.ok { return 1; } scope data.list_destroy(first);
text first_joined; status joined_first = data.list_finish(first, "|", 3, out first_joined); if !joined_first.ok { return 2; } io.println(first_joined);
data.TextList second; status second_split = data.list_split("aaaaa", "aa", 3, 1, out second); if !second_split.ok { return 3; } scope data.list_destroy(second);
text second_joined; status joined_second = data.list_finish(second, "|", 3, out second_joined); if !joined_second.ok { return 4; } io.println(second_joined);
data.TextList prefix; status prefix_split = data.list_split("aaaabaaaab", "aaab", 3, 2, out prefix); if !prefix_split.ok { return 5; } scope data.list_destroy(prefix);
text prefix_joined; status joined_prefix = data.list_finish(prefix, "|", 4, out prefix_joined); if !joined_prefix.ok { return 6; } io.println(prefix_joined);
''', '|ba\n||a\na|a|\n'),
    ("split-limits", r'''text[7] sources = {"x","a,b,c","ab,cd","","x","x","a"};
text[7] delimiters = {"",",",",",",",",",",",","};
usize[7] items = {1,2,2,0,4097,1,1}; usize[7] limits = {1,3,3,0,1,1048577,0}; usize index = 0;
while index < 7 {
data.TextList rejected; status split = data.list_split(sources[index], delimiters[index], items[index], limits[index], out rejected);
if split.ok { data.list_destroy(rejected); return 1; }
if index == 0 { if split.code != 3 { return 2; } } else if split.code != 2 { return 2; }
index = index + 1;
}
data.TextList empty; status empties = data.list_split(",,", ",", 3, 0, out empty); if !empties.ok { return 3; } scope data.list_destroy(empty);
if data.list_count(empty) != 3 { return 4; }
data.TextList maximum; status max_limits = data.list_split("x", ",", 4096, 1048576, out maximum); if !max_limits.ok { return 5; } scope data.list_destroy(maximum);
text large = "x"; index = 0; while index < 20 { large = text.concat(large, large); index = index + 1; }
text excessive = text.concat(large, "x");
data.TextList too_long; status source_limit = data.list_split(excessive, ",", 1, 1, out too_long);
if source_limit.ok { data.list_destroy(too_long); return 6; } if source_limit.code != 2 { return 7; }
data.TextList long_delimiter; status delimiter_limit = data.list_split("", excessive, 1, 0, out long_delimiter);
if delimiter_limit.ok { data.list_destroy(long_delimiter); return 8; } if delimiter_limit.code != 2 { return 9; }
io.println("split limits preserved");
''', 'split limits preserved\n'),
    ("split-cleanup", r'''usize index = 0;
while index < 100 {
data.TextList rejected; status limited = data.list_split("a,b,c", ",", 2, 1048576, out rejected);
if limited.ok { data.list_destroy(rejected); return 1; } if limited.code != 2 { return 2; }
data.TextList fields; status split = data.list_split("x,", ",", 2, 1048576, out fields); if !split.ok { return 3; } scope data.list_destroy(fields);
if data.list_count(fields) != 2 { return 4; }
index = index + 1;
}
text snapshot = "";
{ data.TextList temporary; status split = data.list_split("left:right", ":", 2, 9, out temporary); if !split.ok { return 5; } scope data.list_destroy(temporary);
text item; status selected = data.list_at(temporary, 1, out item); if !selected.ok { return 6; } snapshot = item; }
if snapshot != "right" { return 7; }
io.println("split cleanup bounded");
''', 'split cleanup bounded\n'),
    ("json-values", r'''data.JsonDocument document;
status parsed = data.json_parse("{\"s\":\"A\\n\\uD83D\\uDE42世界\",\"n\":-0.12300E+004,\"a\":[true,null]}", 512, 16, 8, out document);
if !parsed.ok { io.print(parsed.code); return 1; } scope data.json_destroy(document);
data.JsonNode root = data.json_root(document); data.JsonNode string_node;
status found_string = data.json_member(document, root, "s", out string_node); if !found_string.ok { return 2; }
text string_value; status string_read = data.json_string(document, string_node, out string_value); if !string_read.ok { return 3; } io.println(string_value);
data.JsonNode number_node; status found_number = data.json_member(document, root, "n", out number_node); if !found_number.ok { return 4; }
text number; status number_read = data.json_number(document, number_node, out number); if !number_read.ok { return 5; } io.println(number);
data.JsonNode array; status found_array = data.json_member(document, root, "a", out array); if !found_array.ok { return 6; }
usize count; status counted = data.json_count(document, array, out count); if !counted.ok || count != 2 { return 7; }
data.JsonNode boolean_node; status selected = data.json_at(document, array, 0, out boolean_node); if !selected.ok { return 8; }
bool boolean; status read_boolean = data.json_boolean(document, boolean_node, out boolean); if !read_boolean.ok || !boolean { return 9; }
text key; status key_read = data.json_key(document, number_node, out key); if !key_read.ok || key != "n" { return 10; }
text encoded; status serialized = data.json_serialize(document, 512, out encoded); if !serialized.ok { return 11; } io.println(encoded);
''', 'A\n🙂世界\n-0.12300E+004\n{"s":"A\\u000a🙂世界","n":-0.12300E+004,"a":[true,null]}\n'),
    ("json-bytes-snapshot", r'''memory.Bytes source; status encoded = text.encode_utf8("{\"x\":[false,\"世界\"]}", out source); if !encoded.ok { return 1; } scope memory.bytes_destroy(source);
data.JsonDocument document; status parsed = data.json_parse_bytes(source, 128, 8, 4, out document); if !parsed.ok { return 2; } scope data.json_destroy(document);
status overwritten = memory.set_byte(source, 0, 120); if !overwritten.ok { return 3; }
text serialized; status finished = data.json_serialize(document, 128, out serialized); if !finished.ok { return 4; } io.println(serialized);
data.JsonNode root = data.json_root(document); data.JsonNode absent; status missing = data.json_member(document, root, "absent", out absent); if missing.ok || missing.code != 1 { return 5; }
''', '{"x":[false,"世界"]}\n'),
    ("json-edit", r'''data.JsonDocument document;
status parsed = data.json_parse("{\"count\":0,\"files\":[]}", 512, 16, 8, out document); if !parsed.ok { return 1; } scope data.json_destroy(document);
data.JsonNode old_root = data.json_root(document); data.JsonNode count;
status found = data.json_member(document, old_root, "count", out count); if !found.ok { return 2; }
status changed = data.json_set_number(document, count, "12.00"); if !changed.ok { return 3; }
usize stale_kind; status stale = data.json_kind(document, old_root, out stale_kind); if stale.ok || stale.code != 5 { return 4; }
data.JsonNode root = data.json_root(document); data.JsonNode files;
status found_files = data.json_member(document, root, "files", out files); if !found_files.ok { return 5; }
status appended = data.json_array_append_string(document, files, "report 世界.txt"); if !appended.ok { return 6; }
root = data.json_root(document);
status added = data.json_object_add_boolean(document, root, "complete", true); if !added.ok { return 7; }
root = data.json_root(document); u64 revision = data.json_revision(document);
status duplicate = data.json_object_add_null(document, root, "complete"); if duplicate.ok || duplicate.code != 7 { return 8; }
if data.json_revision(document) != revision { return 9; }
text encoded; status serialized = data.json_serialize(document, 512, out encoded); if !serialized.ok { return 10; } io.println(encoded);
data.JsonNode current_count; status selected = data.json_member(document, root, "count", out current_count); if !selected.ok { return 11; }
status invalid_number = data.json_set_number(document, current_count, "01"); if invalid_number.ok || invalid_number.code != 3 { return 12; }
text preserved; status read = data.json_number(document, current_count, out preserved); if !read.ok || preserved != "12.00" { return 13; }
''', '{"count":12.00,"files":["report 世界.txt"],"complete":true}\n'),
    ("json-handles", r'''data.JsonDocument first; status parsed_first = data.json_parse("[]", 32, 4, 4, out first); if !parsed_first.ok { return 1; } scope data.json_destroy(first);
data.JsonDocument second; status parsed_second = data.json_parse("{}", 32, 4, 4, out second); if !parsed_second.ok { return 2; } scope data.json_destroy(second);
data.JsonNode foreign = data.json_root(first); usize kind; status denied = data.json_kind(second, foreign, out kind); if denied.ok || denied.code != 5 { return 3; }
data.JsonNode root = data.json_root(first); status changed = data.json_array_append_number(first, root, "1e9999"); if !changed.ok { return 4; }
status old = data.json_array_append_null(first, root); if old.ok || old.code != 5 { return 5; }
text small; status limited = data.json_serialize(first, 2, out small); if limited.ok || limited.code != 2 { return 6; }
root = data.json_root(first); data.JsonNode absent; status missing = data.json_at(first, root, 1, out absent); if missing.ok || missing.code != 6 { return 7; }
text encoded; status serialized = data.json_serialize(first, 32, out encoded); if !serialized.ok { return 8; } io.println(encoded);
''', '[1e9999]\n'),
    ("json-invalid", r'''text[18] invalid = {"", "01", "1.", "1e+", "NaN", "[1,]", "{\"a\":1,}", "{\"a\":}", "true false", "\"\\uD800\"", "\"\\uDC00\"", "\"\\uD800\\u0041\"", "\"\\x20\"", "[", "{a:1}", "+1", "\"line\nraw\"", "\"\\u00xz\""};
usize index = 0;
while index < 18 { data.JsonDocument rejected; status parsed = data.json_parse(invalid[index], 128, 16, 8, out rejected); if parsed.ok { data.json_destroy(rejected); io.print(index); return 1; } if parsed.code != 3 { io.print(parsed.code); return 2; } index = index + 1; }
data.JsonDocument duplicate; status duplicated = data.json_parse("{\"a\":1,\"\\u0061\":2}", 128, 16, 8, out duplicate); if duplicated.ok { data.json_destroy(duplicate); return 3; } if duplicated.code != 7 { return 4; }
data.JsonDocument deep; status depth = data.json_parse("[[0]]", 64, 16, 1, out deep); if depth.ok { data.json_destroy(deep); return 5; } if depth.code != 2 { return 6; }
data.JsonDocument limited; status limit = data.json_parse("[1,2]", 64, 2, 8, out limited); if limit.ok { data.json_destroy(limited); return 7; } if limit.code != 2 { return 8; }
io.println("invalid rejected");
''', 'invalid rejected\n'),
    ("json-utf8", r'''memory.Bytes invalid; status allocated = memory.allocate(6, out invalid); if !allocated.ok { return 1; } scope memory.bytes_destroy(invalid);
u8[12] payload = {192,128,237,160,128,244,144,128,128,226,130,128};
usize[5] starts = {0,2,5,9,11}; usize[5] lengths = {2,3,4,2,1}; usize index = 0;
while index < 5 {
invalid.length = 6; status opening = memory.set_byte(invalid, 0, 34); if !opening.ok { return 2; }
usize part = 0; while part < lengths[index] { status stored = memory.set_byte(invalid, part + 1, payload[starts[index] + part]); if !stored.ok { return 3; } part = part + 1; }
status closing = memory.set_byte(invalid, lengths[index] + 1, 34); if !closing.ok { return 4; } invalid.length = lengths[index] + 2;
data.JsonDocument rejected; status parsed = data.json_parse_bytes(invalid, 32, 4, 2, out rejected); if parsed.ok { data.json_destroy(rejected); return 5; } if parsed.code != 3 { return 6; }
index = index + 1;
}
data.JsonDocument controls; status parsed_controls = data.json_parse("\"\\u0000\\b\\f\\n\\r\\t\\\"\\\\/\"", 128, 4, 2, out controls); if !parsed_controls.ok { return 5; } scope data.json_destroy(controls);
text result; status serialized = data.json_serialize(controls, 128, out result); if !serialized.ok { return 6; } io.println(result);
''', '"\\u0000\\u0008\\u000c\\u000a\\u000d\\u0009\\"\\\\/"\n'),
    ("json-mutations", r'''data.JsonDocument document; status parsed = data.json_parse("{\"a\":[]}", 512, 32, 8, out document); if !parsed.ok { return 1; } scope data.json_destroy(document);
data.JsonNode root = data.json_root(document); status number_added = data.json_object_add_number(document, root, "n", "-12E-00"); if !number_added.ok { return 2; }
root = data.json_root(document); status string_added = data.json_object_add_string(document, root, "s", "old"); if !string_added.ok { return 3; }
root = data.json_root(document); status null_added = data.json_object_add_null(document, root, "z"); if !null_added.ok { return 4; }
root = data.json_root(document); data.JsonNode array; status selected = data.json_member(document, root, "a", out array); if !selected.ok { return 5; }
status boolean_added = data.json_array_append_boolean(document, array, false); if !boolean_added.ok { return 6; }
root = data.json_root(document); data.JsonNode array_again; status selected_again = data.json_member(document, root, "a", out array_again); if !selected_again.ok { return 7; }
status array_null = data.json_array_append_null(document, array_again); if !array_null.ok { return 8; }
root = data.json_root(document); data.JsonNode string_node; status string_found = data.json_member(document, root, "s", out string_node); if !string_found.ok { return 9; }
status string_changed = data.json_set_string(document, string_node, "new\n世界"); if !string_changed.ok { return 10; }
root = data.json_root(document); data.JsonNode number; status number_found = data.json_member(document, root, "n", out number); if !number_found.ok { return 11; }
status boolean_changed = data.json_set_boolean(document, number, true); if !boolean_changed.ok { return 12; }
root = data.json_root(document); data.JsonNode number_again; status number_again_found = data.json_member(document, root, "n", out number_again); if !number_again_found.ok { return 13; }
status null_changed = data.json_set_null(document, number_again); if !null_changed.ok { return 14; }
text serialized; status finished = data.json_serialize(document, 512, out serialized); if !finished.ok { return 15; } io.println(serialized);
''', '{"a":[false,null],"n":null,"s":"new\\u000a世界","z":null}\n'),
    ("json-limits", r'''data.JsonDocument document; status parsed = data.json_parse("[0]", 3, 2, 1, out document); if !parsed.ok { return 1; } scope data.json_destroy(document);
data.JsonNode root = data.json_root(document); status denied_node = data.json_array_append_null(document, root); if denied_node.ok || denied_node.code != 2 { return 2; }
data.JsonNode scalar; status selected = data.json_at(document, root, 0, out scalar); if !selected.ok { return 3; }
status denied_bytes = data.json_set_string(document, scalar, "long"); if denied_bytes.ok || denied_bytes.code != 2 { return 4; }
usize scalar_kind; status kind = data.json_kind(document, scalar, out scalar_kind); if !kind.ok || scalar_kind != 3 { return 5; }
text wrong; status wrong_type = data.json_string(document, scalar, out wrong); if wrong_type.ok || wrong_type.code != 4 { return 6; }
data.JsonNode unavailable; status wrong_member = data.json_member(document, root, "x", out unavailable); if wrong_member.ok || wrong_member.code != 4 { return 7; }
status wrong_edit = data.json_set_null(document, root); if wrong_edit.ok || wrong_edit.code != 4 { return 8; }
text result; status serialized = data.json_serialize(document, 3, out result); if !serialized.ok || result != "[0]" { return 9; }
data.JsonDocument zero_depth; status shallow = data.json_parse("[]", 32, 4, 0, out zero_depth); if !shallow.ok { return 10; } scope data.json_destroy(zero_depth);
data.JsonNode shallow_root = data.json_root(zero_depth); status depth = data.json_array_append_null(zero_depth, shallow_root); if depth.ok || depth.code != 2 { return 11; }
data.JsonDocument oversized; status bytes = data.json_parse("null", 3, 4, 1, out oversized); if bytes.ok { data.json_destroy(oversized); return 12; } if bytes.code != 2 { return 13; }
io.println("limits atomic");
''', 'limits atomic\n'),
    ("duration", """data.Duration first; status converted = data.duration_seconds(2, out first); if !converted.ok { return 1; }
data.Duration second; status milliseconds = data.duration_milliseconds(500, out second); if !milliseconds.ok { return 2; }
data.Duration sum; status added = data.duration_add(first, second, out sum); if !added.ok || sum.nanoseconds != 2500000000 { return 3; }
data.Duration absent; status overflow = data.duration_seconds(18446744074, out absent); if overflow.ok || overflow.code != 2 { return 4; }
data.Duration maximum = data.Duration{nanoseconds = 18446744073709551615};
data.Duration unavailable; status sum_overflow = data.duration_add(maximum, first, out unavailable); if sum_overflow.ok || sum_overflow.code != 2 { return 5; }
io.println("duration checked");
""", "duration checked\n"),
    ("cleanup", r'''usize iteration = 0;
while iteration < 32 {
if cleanup_once() != 0 { return 1; }
iteration = iteration + 1;
}
io.println("cleanup bounded");
''', 'cleanup bounded\n'),
    ("scope-loop-regression", r'''usize iteration = 0;
while iteration < 100 {
memory.Bytes value; status created = memory.allocate(1048576, out value); if !created.ok { return 1; }
scope memory.bytes_destroy(value);
iteration = iteration + 1;
}
io.println("loop cleanup bounded");
''', 'loop cleanup bounded\n'),
    ("scope-block-sentinel", r'''io.println("begin");
{ ScopeMark first = ScopeMark{identifier = 1}; scope scope_mark_destroy(first);
ScopeMark second = ScopeMark{identifier = 2}; scope scope_mark_destroy(second); io.println("body"); }
io.println("after");
''', 'begin\nbody\nd2\nd1\nafter\n'),
    ("scope-loop-sentinel", r'''ScopeMark outer = ScopeMark{identifier = 9}; scope scope_mark_destroy(outer);
usize index = 0;
while index < 3 {
ScopeMark iteration = ScopeMark{identifier = index + 1}; scope scope_mark_destroy(iteration);
{ ScopeMark nested = ScopeMark{identifier = index + 4}; scope scope_mark_destroy(nested);
if index == 0 { index = index + 1; continue; }
if index == 1 { break; }
}
index = index + 1;
}
io.println("end");
''', 'd4\nd1\nd5\nd2\nend\nd9\n'),
    ("scope-return-sentinel", r'''ScopeMark outer = ScopeMark{identifier = 9}; scope scope_mark_destroy(outer);
if scope_return(true) != 42 { return 1; } io.println("result");
''', 'd8\nd7\nresult\nd9\n'),
    ("scope-caller-unwind", r'''ScopeMark outer = ScopeMark{identifier = 1}; scope scope_mark_destroy(outer);
scope_fault(); io.println("unexpected");
''', 'd2\nd1\n'),
)


def manifest(directory, source, disk_libraries=False):
    modules = {"app.main": [str(source).replace("\\", "/")]}
    for name in ("data", "file", "io", "memory", "process", "text"):
        relative = "standard_library/system." + name + "/source/" + name + ".p"
        modules["system." + name] = [str(ROOT / relative).replace("\\", "/") if disk_libraries else "@openc/" + relative]
    path = directory / "openc.project.json"
    path.write_text(json.dumps({"name": directory.name, "edition": "OpenC 1.0", "profile": "standard",
                                "target": "windows-x86_64", "modules": modules}, indent=2) + "\n", encoding="utf-8")
    return path


def command(arguments, cwd):
    return subprocess.run([str(value) for value in arguments], cwd=cwd, capture_output=True,
                          timeout=120, creationflags=subprocess.CREATE_NO_WINDOW)


def verify_allocator(executable, runtime_project, output):
    import re
    output.mkdir(parents=True, exist_ok=False)
    project_digest = hashlib.sha256(runtime_project.read_bytes()).hexdigest()
    project = json.loads(runtime_project.read_text(encoding="utf-8"))
    source_bindings = {}
    renamed = 0
    for module, sources in project["modules"].items():
        resolved = []
        for value in sources:
            path = (runtime_project.parent / value).resolve(strict=True)
            source_bindings[str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
            if path.name == "main_driver.p":
                original = path.read_text(encoding="utf-8")
                authored, count = re.subn(r"\bunsafe i32 main\(\)", "unsafe i32 unused_compiler_entry()", original)
                assert count == 1, "Expected one compiler entry"
                replacement = output / "main_driver.p"
                replacement.write_text(authored, encoding="utf-8")
                path = replacement
                renamed += count
            resolved.append(str(path).replace("\\", "/"))
        project["modules"][module] = resolved
    assert renamed == 1
    source = output / "allocator_probe.p"
    source.write_text(ALLOCATION_PROBE, encoding="utf-8")
    project["modules"]["openc.selfhost.main"].append(str(source).replace("\\", "/"))
    if project.get("windows_manifest"):
        project["windows_manifest"] = str((runtime_project.parent / project["windows_manifest"]).resolve(strict=True))
    project["output_directory"] = str(output / "objects")
    manifest_path = output / "openc.project.json"
    manifest_path.write_text(json.dumps(project, indent=2) + "\n", encoding="utf-8")
    binary = output / "allocator.exe"
    built = run_measured([str(executable), "build", "--project=" + str(manifest_path), "--output=" + str(binary), "--no-cache"],
        cwd=ROOT, timeout_seconds=120, max_private_bytes=256*1024*1024, max_working_set_bytes=64*1024*1024,
        max_captured_output_bytes=4*1024*1024, sample_interval=.01)
    row = {"name": "allocator-live-boundaries", "mode": "internal-native", "status": "FAIL", "build": built,
           "compiler_sha256": hashlib.sha256(executable.read_bytes()).hexdigest(), "runtime_project": str(runtime_project),
           "runtime_project_sha256": project_digest, "runtime_sources_sha256": source_bindings}
    try:
        assert built["exit_code"] == 0 and not built["memory_limit_exceeded"] and not built["timed_out"], "Allocator probe build failed"
        measured = run_measured([str(binary)], cwd=output, timeout_seconds=120,
            max_private_bytes=64*1024*1024, max_working_set_bytes=64*1024*1024, max_captured_output_bytes=65536, sample_interval=.01)
        row["measurement"] = measured
        assert measured["exit_code"] == 0 and not measured["memory_limit_exceeded"] and not measured["timed_out"] and measured["stderr"] == "", "Allocator probe failed"
        assert measured["stdout"] == "12000 releases; aligned compaction; 16MiB/32MiB/8192 caps preserved\n"
        assert hashlib.sha256(runtime_project.read_bytes()).hexdigest() == project_digest, "Frozen runtime project changed"
        assert all(hashlib.sha256(Path(path).read_bytes()).hexdigest() == digest for path, digest in source_bindings.items()), "Frozen runtime source changed"
        row["status"] = "PASS"
    finally:
        (output / "report.json").write_text(json.dumps(row, indent=2) + "\n", encoding="utf-8")
    return row


def verify_persistent(executable, output):
    from verify_sh28_resources import cell, verify_case
    output.mkdir(parents=True, exist_ok=False)
    events = output / "events.txt"
    events.write_bytes(b"")
    path = json.dumps(events.as_posix(), ensure_ascii=False)
    declared = '''import system.file; import system.text;
resource ScopeMarker { usize identifier; }
void marker_destroy(own ScopeMarker value) {
text before; status read=file.read_text(PATH,out before); if !read.ok { return; }
text identifier; status formatted=text.format_u64(cast(u64,value.identifier),out identifier); if !formatted.ok { return; }
status written=file.write_text(PATH,text.concat(before,identifier)); if !written.ok { return; }
}
ScopeMarker held=ScopeMarker{identifier=9}; scope marker_destroy(held);
'''.replace("PATH", path)
    observed = ('text observed; status read=file.read_text(' + path + ',out observed); if read.ok { io.println(observed); }')
    spec = {"name": "persistent-scopes", "exit": 0, "cells": [cell(declared),
        cell('void shift_source(){} { ScopeMarker child=ScopeMarker{identifier=3}; scope marker_destroy(child); } ' + observed, stdout=b"3\n"),
        cell(":reset"), cell('import system.file; ' + observed, stdout=b"39\n"), cell(":quit")]}
    row = verify_case(executable, output, spec, 30)
    row.update(name="scope-persistent-session", mode="worker", events=events.read_text(encoding="utf-8"))
    if row["events"] != "39":
        row["status"] = "FAIL"
        row["errors"].append("Expected child once, retained owner once on reset")
    (output / "report.json").write_text(json.dumps(row, indent=2) + "\n", encoding="utf-8")
    return row


def verify(executable, output, disk_libraries=False):
    output.mkdir(parents=True, exist_ok=False)
    digest = hashlib.sha256(executable.read_bytes()).hexdigest()
    authored_sources = (ROOT / "standard_library/system.data/source/data.p", ROOT / "programs/SH38_DATA_REPORT/main.p")
    source_hashes = {str(path.relative_to(ROOT)).replace("\\", "/"): hashlib.sha256(path.read_bytes()).hexdigest() for path in authored_sources}
    assert all(path.stat().st_size <= 131072 for path in authored_sources), "Source unit exceeds 128 KiB"
    report = {"status": "FAIL", "sha256": digest, "library_source": "disk-diagnostic" if disk_libraries else "embedded", "gui": False,
              "partial": disk_libraries, "coverage": ["text-builders", "text-splitting", "collections", "json", "limits-cleanup"],
              "source_sha256": source_hashes, "cases": [], "programs": []}
    try:
        for name, body, expected in CASES:
            for mode in ("native", "script"):
                directory = output / (name + "-" + mode)
                directory.mkdir()
                source = directory / "main.p"
                authored = PREFIX + (CLEANUP if name == "cleanup" else "") + (SCOPE_HELPERS if name in SCOPE_NAMES else "") + "\ni32 main() {\n" + body + "\nreturn 0;\n}\n"
                if mode == "script":
                    authored += '\ni32 test_exit = main(); io.print("test-exit="); io.print(test_exit); io.println("");\n'
                source.write_text(authored, encoding="utf-8")
                project = manifest(directory, source, disk_libraries)
                row = {"name": name, "mode": mode, "status": "FAIL"}
                report["cases"].append(row)
                if mode == "native":
                    binary = directory / "program.exe"
                    built = command([executable, "build", "--project=" + str(project), "--output=" + str(binary), "--no-cache"], directory)
                    row.update(build_exit=built.returncode, build_stdout=built.stdout.decode("utf-8", "replace"), build_stderr=built.stderr.decode("utf-8", "replace"))
                    assert built.returncode == 0, row
                    arguments = [str(binary)]
                else:
                    arguments = [str(executable), "script", str(source)]
                measurement = run_measured(arguments, cwd=directory, timeout_seconds=120,
                    max_private_bytes=64*1024*1024, max_working_set_bytes=64*1024*1024,
                    max_captured_output_bytes=1024*1024, sample_interval=.01)
                row["measurement"] = measurement
                wanted = expected + ("test-exit=0\n" if mode == "script" and name != "scope-caller-unwind" else "")
                bounded = not any(measurement[key] for key in ("memory_limit_exceeded", "timed_out", "stdout_truncated", "stderr_truncated"))
                success = bounded and measurement["exit_code"] == 0 and measurement["stdout"] == wanted and measurement["stderr"] == ""
                if name == "scope-caller-unwind":
                    success = bounded and measurement["exit_code"] != 0 and measurement["stdout"] == wanted and bool(measurement["stderr"])
                row["status"] = "PASS" if success else "FAIL"
                print(name + " " + mode + " " + row["status"], flush=True)
        for mode in ("native", "script"):
            directory = output / ("scope-reserved-owner-" + mode)
            directory.mkdir()
            source = directory / "main.p"
            authored = PREFIX + "\nresource Reserved{ptr byte pointer;}void reserved_destroy(own Reserved value){}\ni32 main(){Reserved value=Reserved{pointer=null};scope reserved_destroy(value);ref Reserved borrowed=value;reserved_destroy(value);io.println(\"unexpected\");return 0;}\n"
            if mode == "script":
                authored += "\nmain();\n"
            source.write_text(authored, encoding="utf-8")
            project = manifest(directory, source, disk_libraries)
            arguments = [executable, "check", "--project=" + str(project)] if mode == "native" else [executable, "script", source]
            result = command(arguments, directory)
            diagnostic = result.stdout.decode("utf-8", "replace") + result.stderr.decode("utf-8", "replace")
            valid = result.returncode != 0 and "unexpected\n" not in result.stdout.decode("utf-8", "replace") and ("OWN" in diagnostic or "ownership" in diagnostic)
            row = {"name": "scope-reserved-owner", "mode": mode, "exit": result.returncode, "diagnostic": diagnostic, "status": "PASS" if valid else "FAIL"}
            report["cases"].append(row)
            print(row["name"] + " " + mode + " " + row["status"], flush=True)
        tree = output / "report-input"
        tree.mkdir()
        (tree / "first.txt").write_text("first", encoding="utf-8")
        (tree / "世界🙂.txt").write_text("second", encoding="utf-8")
        (tree / "nested").mkdir()
        (tree / "nested" / "ignored.txt").write_text("not recursive", encoding="utf-8")
        for mode in ("native", "script"):
            directory = output / ("data-report-" + mode)
            directory.mkdir()
            source = directory / "main.p"
            authored = (ROOT / "programs/SH38_DATA_REPORT/main.p").read_text(encoding="utf-8")
            if mode == "script":
                authored += "\nprocess.exit(main());\n"
            source.write_text(authored, encoding="utf-8")
            project = manifest(directory, source, disk_libraries)
            if mode == "native":
                binary = directory / "program.exe"
                built = command([executable, "build", "--project=" + str(project), "--output=" + str(binary), "--no-cache"], directory)
                assert built.returncode == 0, built.stderr.decode("utf-8", "replace") + built.stdout.decode("utf-8", "replace")
                prefix = [binary]
            else:
                prefix = [executable, "script", source, "--"]
            program_rows = []
            for name, arguments, code in (("report", [tree], 0), ("report-missing", [tree / "missing"], 3), ("report-usage", [], 2)):
                result = command([*prefix, *arguments], directory)
                row = {"name": name, "mode": mode, "exit": result.returncode, "stdout": result.stdout.decode("utf-8", "replace"), "stderr": result.stderr.decode("utf-8", "replace"), "status": "FAIL"}
                report["cases"].append(row)
                valid = result.returncode == code
                if code == 0:
                    observed = json.loads(row["stdout"])
                    valid = valid and row["stderr"] == "" and observed["count"] == 2 and len(observed["files"]) == 2 and set(observed["files"]) == {"first.txt", "世界🙂.txt"}
                else:
                    valid = valid and row["stdout"] == "" and bool(row["stderr"])
                row["status"] = "PASS" if valid else "FAIL"
                program_rows.append(row)
                print(name + " " + mode + " " + row["status"], flush=True)
            report["programs"].append({"name": "SH38_DATA_REPORT", "execution": mode, "status": "PASS" if all(row["status"] == "PASS" for row in program_rows) else "FAIL"})
        report["cases"].append(verify_persistent(executable, output / "persistent"))
        assert hashlib.sha256(executable.read_bytes()).hexdigest() == digest
        assert all(hashlib.sha256(path.read_bytes()).hexdigest() == source_hashes[str(path.relative_to(ROOT)).replace("\\", "/")] for path in authored_sources), "Authored sources changed during verification"
        assert all(row["status"] == "PASS" for row in report["cases"]), "One or more public data cases failed; see report.json"
        report["status"] = "PASS"
    except Exception as error:
        report["error"] = str(error)
        raise
    finally:
        (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def verify_complete(executable, output, runtime_project, disk_libraries=False):
    if output.exists():
        raise ValueError("Choose a fresh output directory")
    errors = []
    try:
        report = verify(executable, output, disk_libraries)
    except Exception as error:
        report_path = output / "report.json"
        if not report_path.is_file():
            raise
        report = json.loads(report_path.read_text(encoding="utf-8"))
        errors.append(str(error))
    report["allocator_probe_required"] = True
    report["runtime_project"] = {"path": str(runtime_project), "sha256": hashlib.sha256(runtime_project.read_bytes()).hexdigest()}
    allocator_output = output / "allocator"
    try:
        probe = verify_allocator(executable, runtime_project, allocator_output)
    except Exception as error:
        probe_path = allocator_output / "report.json"
        probe = json.loads(probe_path.read_text(encoding="utf-8")) if probe_path.is_file() else {
            "name": "allocator-live-boundaries", "mode": "internal-native", "status": "FAIL"}
        probe["error"] = str(error)
        errors.append("Mandatory allocator boundary probe: " + str(error))
    report["cases"].append(probe)
    report["cache_probe_required"] = True
    cache_output = output / "cache-probe"
    cache_report = {"status": "FAIL", "cases": []}
    try:
        from verify_sh38_vm_cache import EXPECTED_CASES, verify as verify_cache
        cache_report = verify_cache(executable, runtime_project, cache_output)
        assert cache_report.get("status") == "PASS", "Cache ownership/invalidation probe failed"
        assert [row.get("name") for row in cache_report.get("cases", [])] == list(EXPECTED_CASES), "Cache probe inventory differs"
        assert all(row.get("status") == "PASS" for row in cache_report["cases"]), "Cache probe observation failed"
        assert cache_report.get("compiler_sha256") == report["sha256"] and cache_report.get("compiler_bytes") == executable.stat().st_size, "Cache probe compiler binding differs"
        assert Path(cache_report.get("runtime_project", "")).resolve() == runtime_project.resolve(), "Cache probe runtime project differs"
        assert cache_report.get("runtime_project_sha256") == report["runtime_project"]["sha256"], "Cache probe runtime project hash differs"
        assert cache_report.get("runtime_sources_sha256") and cache_report.get("runtime_sources_sha256") == probe.get("runtime_sources_sha256"), "Cache probe frozen runtime sources differ"
        assert cache_report.get("cache_hard_limit_bytes") == 16777216, "Cache probe hard limit differs"
        fixture = ROOT / "standard_library/system.http/tests/vm_cache_probe.p"
        assert cache_report.get("probe_sha256") == hashlib.sha256(fixture.read_bytes()).hexdigest(), "Cache probe fixture differs"
        assert hashlib.sha256(executable.read_bytes()).hexdigest() == report["sha256"], "Compiler changed during cache verification"
        assert hashlib.sha256(runtime_project.read_bytes()).hexdigest() == report["runtime_project"]["sha256"], "Frozen runtime project changed during cache verification"
    except Exception as error:
        cache_report.setdefault("error", str(error))
        errors.append("Mandatory cache ownership/invalidation probe: " + str(error))
    report["cache_probe"] = cache_report
    report["cases"].extend(dict(row, mode="internal-native") for row in cache_report.get("cases", []))
    try:
        from verify_sh38_vm_cache import qualification_errors
        errors.extend(qualification_errors(report, report["sha256"], runtime_project))
    except Exception as error:
        errors.append("Mandatory cache evidence validation: " + str(error))
    report["status"] = "PASS" if not errors and all(row["status"] == "PASS" for row in report["cases"]) else "FAIL"
    if errors:
        report["errors"] = errors
    (output / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--runtime-project", type=Path, required=True, help="Frozen selfhost project bound to this compiler; allocator boundaries are mandatory")
    parser.add_argument("--disk-libraries", action="store_true", help="Use workspace libraries for diagnostics instead of the embedded SDK")
    arguments = parser.parse_args()
    result = verify_complete(arguments.executable.resolve(strict=True), arguments.output.resolve(), arguments.runtime_project.resolve(strict=True), arguments.disk_libraries)
    print(json.dumps({"status": result["status"], "cases": len(result["cases"]), "sha256": result["sha256"]}))
    raise SystemExit(0 if result["status"] == "PASS" else 1)
