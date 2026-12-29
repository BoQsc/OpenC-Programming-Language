import system.data;
import system.io;
import system.memory;
import system.text;

i32 main() {
data.Duration first; status converted = data.duration_seconds(2, out first); if !converted.ok { return 1; }
data.Duration second; status milliseconds = data.duration_milliseconds(500, out second); if !milliseconds.ok { return 2; }
data.Duration sum; status added = data.duration_add(first, second, out sum); if !added.ok || sum.nanoseconds != 2500000000 { return 3; }
data.Duration absent; status overflow = data.duration_seconds(18446744074, out absent); if overflow.ok || overflow.code != 2 { return 4; }
data.Duration maximum = data.Duration{nanoseconds = 18446744073709551615};
data.Duration unavailable; status sum_overflow = data.duration_add(maximum, first, out unavailable); if sum_overflow.ok || sum_overflow.code != 2 { return 5; }
io.println("duration checked");

return 0;
}
