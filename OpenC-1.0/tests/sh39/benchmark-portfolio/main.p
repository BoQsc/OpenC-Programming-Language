import system.io;

i32 main() {
    unsafe {
        if !sh39_benchmark_portfolio_statistics_contract() { return 1; }
        io.println("benchmark-portfolio-statistics-contract-ok");
    }
    return 0;
}
