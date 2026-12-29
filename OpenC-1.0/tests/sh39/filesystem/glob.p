import system.file;
import system.io;

bool matches(text pattern, text value, bool expected) {
    bool actual; status checked = file.glob_match(pattern, value, out actual); if !checked.ok { return false; } return actual == expected;
}

i32 main() {
    if !matches("*.p", "main.p", true) || !matches("*.p", "dir/main.p", false) { return 1; }
    if !matches("**/*.p", "main.p", true) || !matches("**/*.p", "one/two/main.p", true) { return 2; }
    if !matches("one/**/main.p", "one/main.p", true) || !matches("one/**/main.p", "one/two/deep/main.p", true) { return 3; }
    if !matches("?.p", "界.p", true) || !matches("?.p", "世界.p", false) || !matches("??.p", "世界.p", true) { return 4; }
    if !matches("**", "a/b/c", true) || !matches("*", "a/b", false) || !matches("?", "/", false) { return 5; }
    if !matches("", "", true) || !matches("*", "", true) || !matches("?", "", false) { return 6; }
    if !matches("a*b*c", "axbybc", true) || !matches("**/a*/b?.p", "d/abc/b界.p", true) { return 7; }
    if !matches("a/**/b/*.p", "a/b/test.p", true) || !matches("a/**/b/*.p", "a/x/b/z/test.p", false) { return 8; }
    bool invalid; status backslash = file.glob_match("a\\b", "a/b", out invalid); if backslash.code != 2 { return 9; }
    io.println("SH39 UTF8 glob matching PASS"); return 0;
}
