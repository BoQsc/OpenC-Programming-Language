i32 main() {
    Token value = Token{identifier = 7};
    release(value);
    if inspect(value) != 7 { return 1; }
    return 0;
}
