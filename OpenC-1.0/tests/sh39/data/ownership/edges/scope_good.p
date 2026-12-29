i32 main() {
    Token value = create();
    { scope release(value); }
    return 0;
}
