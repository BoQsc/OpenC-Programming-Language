import system.utility;
import system.memory;
import system.text;
import system.io;

i32 vector(text input, text expected) {
    memory.Bytes bytes;
    status encoded = text.encode_utf8(input, out bytes);
    if !encoded.ok { return 1; }
    scope memory.bytes_destroy(bytes);
    utility.Sha256 hash;
    status created = utility.sha256_begin(cast(u64, bytes.length), out hash);
    if !created.ok { return 2; }
    scope utility.sha256_destroy(hash);
    usize index = 0;
    while index < bytes.length {
        status updated = utility.sha256_update(hash, bytes, index, 1);
        if !updated.ok { return 3; }
        index = index + 1;
    }
    status invalid = utility.sha256_update(hash, bytes, bytes.length + 1, 0);
    if invalid.ok || invalid.code != 6 { return 4; }
    if bytes.length > 0 {
        status over = utility.sha256_update(hash, bytes, 0, 1);
        if over.ok || over.code != 2 { return 5; }
    }
    memory.Bytes digest;
    status finished = utility.sha256_finish(hash, out digest);
    if !finished.ok { return 6; }
    scope memory.bytes_destroy(digest);
    text hex;
    status printed = utility.hex_encode(digest, out hex);
    if !printed.ok { return 7; }
    if hex != expected { io.println(hex); return 8; }
    memory.Bytes again;
    status twice = utility.sha256_finish(hash, out again);
    if twice.ok { memory.bytes_destroy(again); return 9; }
    if twice.code != 5 { return 10; }
    status late = utility.sha256_update(hash, bytes, 0, 0);
    if late.ok || late.code != 5 { return 11; }
    memory.Bytes single;
    status one = utility.sha256(bytes, out single);
    if !one.ok { return 12; }
    scope memory.bytes_destroy(single);
    text single_hex;
    status formatted = utility.hex_encode(single, out single_hex);
    if !formatted.ok { return 13; }
    if single_hex != expected { return 14; }
    io.println(hex);
    return 0;
}

i32 main() {
    i32 empty = vector("", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
    if empty != 0 { return empty; }
    i32 abc = vector("abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    if abc != 0 { return abc; }
    i32 padding = vector("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq", "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1");
    if padding != 0 { return padding; }
    i32 boundary55 = vector("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318");
    if boundary55 != 0 { return boundary55; }
    i32 boundary63 = vector("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "7d3e74a05d7db15bce4ad9ec0658ea98e3f06eeecf16b4c6fff2da457ddc2f34");
    if boundary63 != 0 { return boundary63; }
    i32 boundary64 = vector("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb");
    if boundary64 != 0 { return boundary64; }
    i32 boundary65 = vector("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "635361c48bb9eab14198e76ea8ab7f1a41685d6ad62aa9146d301d4f17eb0ae0");
    if boundary65 != 0 { return boundary65; }
    utility.Sha256 hash;
    status created = utility.sha256_begin(2000000, out hash);
    if !created.ok { return 20; }
    scope utility.sha256_destroy(hash);
    memory.Bytes chunk;
    status allocated = memory.allocate(1000, out chunk);
    if !allocated.ok { return 21; }
    scope memory.bytes_destroy(chunk);
    usize index = 0;
    while index < 1000 {
        status stored = memory.set_byte(chunk, index, 97);
        if !stored.ok { return 22; }
        index = index + 1;
    }
    index = 0;
    while index < 2000 {
        status updated = utility.sha256_update(hash, chunk, 0, 1000);
        if !updated.ok { return 23; }
        index = index + 1;
    }
    memory.Bytes digest;
    status finished = utility.sha256_finish(hash, out digest);
    if !finished.ok { return 24; }
    scope memory.bytes_destroy(digest);
    text hex;
    status formatted = utility.hex_encode(digest, out hex);
    if !formatted.ok { return 25; }
    io.println(hex);
    utility.Sha256 excessive;
    status denied = utility.sha256_begin(2305843009213693952, out excessive);
    if denied.ok { utility.sha256_destroy(excessive); return 26; }
    return 0;
}
