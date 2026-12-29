i32 main() {
    Token value;
    status created = acquire(out value);
    bool copied = created.ok;
    if !copied { return 1; }
    release(value);
    return 0;
}
