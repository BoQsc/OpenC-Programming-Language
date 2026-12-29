import system.io;
import system.path;
import system.text;

i32 main() {
    if !text.starts_with("世界-prefix", "世界") || !text.ends_with("世界-prefix", "fix") { return 1; }
    if !text.starts_with("", "") || !text.ends_with("abc", "") || text.ends_with("a", "ba") { return 2; }
    text replaced; status changed = text.replace_all("a世界a世界", "世界", "!", 4, out replaced);
    if !changed.ok { return 3; } if replaced != "a!a!" { return 4; }
    text empty; status erased = text.replace_all("aaaa", "aa", "", 0, out empty);
    if !erased.ok { return 5; } if empty != "" { return 6; }
    text overlap; status overlapping = text.replace_all("aaa", "aa", "b", 2, out overlap);
    if !overlapping.ok { return 7; } if overlap != "ba" { return 8; }
    text rejected; status overflow = text.replace_all("aaaa", "a", "zz", 7, out rejected); if overflow.ok { return 9; }
    text invalid; status zero = text.replace_all("a", "", "x", 100, out invalid); if zero.ok { return 10; }
    text suffix; status stripped = text.strip_prefix("世界name", "世界", out suffix);
    if !stripped.ok { return 11; } if suffix != "name" { return 12; }
    text prefix; status ending = text.strip_suffix("name世界", "世界", out prefix);
    if !ending.ok { return 13; } if prefix != "name" { return 14; }
    text missing; status absent = text.strip_suffix("abc", "d", out missing); if absent.code != 1 { return 15; }
    text split; status split_utf8 = text.slice_bytes("世界", 1, 3, out split); if split_utf8.ok { return 16; }
    PathParts parts; status parsed = path.parts("C:\\build\\a/../世界.gen.p", out parts);
    if !parsed.ok { return 17; }
    if parts.directory != "C:/build" || parts.filename != "世界.gen.p" || parts.stem != "世界.gen" || parts.extension != ".p" { return 18; }
    PathParts hidden; status dotted = path.parts(".gitignore", out hidden);
    if !dotted.ok { return 19; } if hidden.stem != ".gitignore" || hidden.extension != "" || hidden.directory != "." { return 20; }
    PathParts root; status rooted = path.parts("C:/", out root);
    if !rooted.ok { return 21; } if root.directory != "C:/" || root.filename != "" { return 22; }
    PathParts relative; status plain = path.parts("README", out relative);
    if !plain.ok { return 23; } if relative.stem != "README" || relative.extension != "" { return 24; }
    PathParts share; status unc = path.parts("//server/share/", out share);
    if !unc.ok { return 25; } if share.directory != "//server/share" || share.filename != "" { return 26; }
    PathParts drive; status drive_relative = path.parts("C:local.p", out drive);
    if !drive_relative.ok { return 27; } if drive.directory != "C:" || drive.stem != "local" || drive.extension != ".p" { return 28; }
    io.println("SH39 text/path PASS"); return 0;
}
