i32 main() {
    Token value;
    status created = acquire_if(true, out value);
    if created.ok {
        scope release(value);
        if inspect(value) != 7 { return 1; }
    }
    return 0;
}
