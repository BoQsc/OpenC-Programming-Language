i32 main() {
    Token value = Token{identifier = 7};
    scope release(value);
    release(value);
    return 0;
}
