i32 main() {
    Token value;
    status created = acquire_if(false, out value);
    if !created.ok { return 0; }
    scope release(value);
    return 0;
}
