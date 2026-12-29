i32 main() {
    Token value;
    status created = acquire(out value);
    if 0 != created.code { return 1; }
    scope release(value);
    return 0;
}
