i32 continuing_value(bool ready) {
    i32 value;
    if ready { return 7; } else { value = 11; }
    return value;
}

i32 main() { return continuing_value(true) + continuing_value(false); }
