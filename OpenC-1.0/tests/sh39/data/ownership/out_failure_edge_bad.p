i32 main() {
    Token value;
    status created = acquire_if(false, out value);
    if !created.ok {
        release(value);
        return 0;
    }
    release(value);
    return 0;
}
