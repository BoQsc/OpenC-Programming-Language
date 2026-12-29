i32 main() {
    Token value;
    status original = acquire(out value);
    status copied = original;
    if !copied.ok { return 1; }
    scope release(value);
    return 0;
}
