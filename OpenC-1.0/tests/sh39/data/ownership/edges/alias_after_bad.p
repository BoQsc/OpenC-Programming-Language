i32 main() {
    Token value = create();
    ref Token view = value;
    release(value);
    if view.identifier == 7 { return 0; }
    return 1;
}
