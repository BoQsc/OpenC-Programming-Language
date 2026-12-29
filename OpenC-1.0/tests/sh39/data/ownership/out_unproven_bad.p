i32 main() {
    Token value;
    status created = acquire_if(false, out value);
    release(value);
    return 0;
}
