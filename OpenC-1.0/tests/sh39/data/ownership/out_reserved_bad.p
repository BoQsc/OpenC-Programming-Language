i32 main() {
    Token value;
    status created = acquire(out value);
    if !created.ok { return 1; }
    scope release(value);
    release(value);
    return 0;
}
