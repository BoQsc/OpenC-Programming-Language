import system.memory;

bool sh39_benchmark_portfolio_candidate_first(usize pair, usize observation, bool null_lane) {
    usize ordinal = 0; if null_lane { ordinal = 3; }
    return (pair * 5 + observation + ordinal) % 2 == 1;
}

unsafe f64 sh39_benchmark_portfolio_median(ptr f64 values, usize count) {
    if values == null || count == 0 || count > 31 { return 0.0; }
    usize index = 1;
    while index < count {
        f64 value = *(values + index); usize cursor = index;
        while cursor > 0 && *(values + cursor - 1) > value {
            *(values + cursor) = *(values + cursor - 1); cursor = cursor - 1;
        }
        *(values + cursor) = value; index = index + 1;
    }
    if count % 2 == 1 { return *(values + count / 2); }
    return (*(values + count / 2 - 1) + *(values + count / 2)) / 2.0;
}

bool sh39_benchmark_portfolio_gain(f64 delta, f64 floor, usize wins, usize pairs) {
    return pairs == 31 && floor >= 0.0 && delta < -floor && wins > pairs / 2 && wins <= pairs;
}

unsafe bool sh39_benchmark_portfolio_statistics_contract() {
    f64[4] even = {9.0, -1.0, 7.0, 3.0};
    f64[5] odd = {9.0, -5.0, 3.0, -1.0, 7.0};
    if sh39_benchmark_portfolio_median(&even[0], 4) != 5.0 ||
        sh39_benchmark_portfolio_median(&odd[0], 5) != 3.0 ||
        sh39_benchmark_portfolio_median(null, 0) != 0.0 { return false; }
    if !sh39_benchmark_portfolio_gain(-0.2, 0.1, 16, 31) ||
        sh39_benchmark_portfolio_gain(-0.1, 0.1, 31, 31) ||
        sh39_benchmark_portfolio_gain(-0.2, 0.1, 15, 31) ||
        sh39_benchmark_portfolio_gain(-0.2, 0.1, 16, 30) ||
        sh39_benchmark_portfolio_gain(0.0, 0.0, 31, 31) ||
        sh39_benchmark_portfolio_gain(-0.2, -0.1, 31, 31) ||
        sh39_benchmark_portfolio_gain(-0.2, 0.1, 32, 31) { return false; }
    usize pair = 0;
    while pair < 31 {
        usize observation = 0;
        while observation < 5 {
            bool cold = sh39_benchmark_portfolio_candidate_first(pair, observation, false);
            bool null_lane = sh39_benchmark_portfolio_candidate_first(pair, observation, true);
            if cold != ((pair * 5 + observation) % 2 == 1) || cold == null_lane { return false; }
            observation = observation + 1;
        }
        pair = pair + 1;
    }
    return true;
}
