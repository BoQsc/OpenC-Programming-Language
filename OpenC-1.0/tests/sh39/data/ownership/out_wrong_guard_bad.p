i32 main() {
    Token value;
    status created = acquire_if(false, out value);
    status unrelated = status{code = 0};
    if !unrelated.ok { return 1; }
    release(value);
    return 0;
}
