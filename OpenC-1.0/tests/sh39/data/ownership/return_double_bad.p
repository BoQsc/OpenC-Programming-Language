i32 main() {
    Token value = create();
    release(value);
    release(value);
    return 0;
}
