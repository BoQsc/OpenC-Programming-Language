import system.io;

i32 main() {
    if sh39_lifetime_worker_budget(1000, 1000) != 120000 { return 1; }
    if sh39_lifetime_worker_budget(1000, 1001) != 119999 { return 2; }
    if sh39_lifetime_worker_budget(1000, 120999) != 1 { return 3; }
    if sh39_lifetime_worker_budget(1000, 121000) != 0 { return 4; }
    if sh39_lifetime_worker_budget(1000, 121001) != 0 { return 5; }
    if sh39_lifetime_worker_budget(1000, 999) != 0 { return 6; }
    if sh39_lifetime_worker_budget(~cast(usize, 0), 0) != 0 { return 7; }
    io.println("worker suite budget PASS 7 checks"); return 0;
}
