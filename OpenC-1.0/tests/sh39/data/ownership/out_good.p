i32 main() {
    Token value;
    status created = acquire(out value);
    if !created.ok { return 1; }
    scope release(value);
    if inspect(value) != 7 { return 2; }
    return 0;
}
