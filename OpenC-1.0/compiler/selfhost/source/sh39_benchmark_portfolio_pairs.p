import system.file;
import system.memory;
import system.text;

unsafe void sh39_benchmark_portfolio_aggregate(ref DBuffer target, ref DBuffer observations, text digest,
    f64 seconds, usize private_bytes, usize working_bytes, usize job_bytes, usize count, bool complete) {
    text first = ""; JsonState state = JsonState{cursor = 0, failed = false};
    if count > 0 && sh39_json_value(d_buffer_text(observations), state, 0) && !state.failed {
        first = project_slice(d_buffer_text(observations), 0, state.cursor);
    }
    if complete && first == "" { target.ok = false; }
    d_put(target, "{\"measurement\":{\"elapsed_seconds\":"); sh39_benchmark_portfolio_number(target, seconds);
    d_put(target, ",\"peak_private_bytes\":"); d_put_usize(target, private_bytes);
    d_put(target, ",\"peak_working_set_bytes\":"); d_put_usize(target, working_bytes);
    d_put(target, ",\"peak_job_private_bytes\":"); d_put_usize(target, job_bytes);
    text first_measurement = sh39_json_field(first, "measurement");
    text guard = sh39_json_field(first_measurement, "native_guard");
    d_put(target, ",\"native_guard\":"); if guard != "" { d_put(target, guard); } else { d_put(target, "null"); }
    d_put(target, "},\"sha256\":"); sh39_json_text(target, digest);
    d_put(target, ",\"cache\":"); text cache = sh39_json_field(first, "cache");
    if cache != "" { d_put(target, cache); } else { d_put(target, "{}"); }
    d_put(target, ",\"frontend\":"); text frontend = sh39_json_field(first, "frontend");
    if frontend != "" { d_put(target, frontend); } else { d_put(target, "{}"); }
    d_put(target, ",\"phases_ms\":"); text phases = sh39_json_field(first, "phases_ms");
    if phases != "" { d_put(target, phases); } else { d_put(target, "null"); }
    d_put(target, ",\"observations\":["); d_put(target, d_buffer_text(observations));
    d_put(target, "],\"observation_count\":"); d_put_usize(target, count); d_put(target, ",\"aggregation\":");
    if complete && count == 5 { sh39_json_text(target, "arithmetic_mean_of_independent_processes"); }
    else { sh39_json_text(target, "partial_observations_not_decision_input"); } d_put_byte(target, 125);
}

unsafe bool sh39_benchmark_portfolio_pair(text compiler, text baseline, text fixture, text work, usize pair,
    bool null_lane, usize groups, text image_hash, ref usize number, ref f64 direct_seconds,
    ref f64 candidate_seconds, ref DBuffer report) {
    DBuffer direct = d_buffer_create(8388608); DBuffer candidate = d_buffer_create(8388608);
    f64 direct_sum = 0.0; f64 candidate_sum = 0.0;
    usize direct_private = 0; usize direct_working = 0; usize direct_job = 0;
    usize candidate_private = 0; usize candidate_working = 0; usize candidate_job = 0;
    bool passed = true; usize observation = 0; usize direct_count = 0; usize candidate_count = 0;
    while passed && observation < 5 {
        usize side = 0;
        while passed && side < 2 {
            bool candidate_side = sh39_benchmark_portfolio_candidate_first(pair, observation, null_lane);
            if side == 1 { candidate_side = !candidate_side; }
            text tool = baseline; if candidate_side && !null_lane { tool = compiler; }
            DBuffer digest = d_buffer_create(65); DBuffer raw = d_buffer_create(8388608); number = number + 1;
            Sh39BenchmarkPortfolioSample sample = sh39_benchmark_portfolio_sample(tool, fixture, work, number,
                true, groups, image_hash, digest, raw);
            if candidate_side {
                if observation != 0 { d_put_byte(candidate, 44); } d_put(candidate, d_buffer_text(raw));
                candidate_sum = candidate_sum + sample.seconds;
                candidate_count = candidate_count + 1;
                if sample.private_bytes > candidate_private { candidate_private = sample.private_bytes; }
                if sample.working_bytes > candidate_working { candidate_working = sample.working_bytes; }
                if sample.job_bytes > candidate_job { candidate_job = sample.job_bytes; }
            } else {
                if observation != 0 { d_put_byte(direct, 44); } d_put(direct, d_buffer_text(raw));
                direct_sum = direct_sum + sample.seconds;
                direct_count = direct_count + 1;
                if sample.private_bytes > direct_private { direct_private = sample.private_bytes; }
                if sample.working_bytes > direct_working { direct_working = sample.working_bytes; }
                if sample.job_bytes > direct_job { direct_job = sample.job_bytes; }
            }
            passed = sample.passed && raw.ok; d_buffer_destroy(raw); d_buffer_destroy(digest); side = side + 1;
        }
        observation = observation + 1;
    }
    if direct_count != 0 { direct_seconds = direct_sum / cast(f64, direct_count); }
    if candidate_count != 0 { candidate_seconds = candidate_sum / cast(f64, candidate_count); }
    passed = passed && direct_count == 5 && candidate_count == 5;
    d_put(report, "{\"pair\":"); d_put_usize(report, pair + 1); d_put(report, ",\"order\":[");
    bool candidate_first = sh39_benchmark_portfolio_candidate_first(pair, 0, null_lane);
    if candidate_first { d_put(report, "\"candidate\",\"direct\""); } else { d_put(report, "\"direct\",\"candidate\""); }
    d_put(report, "],\"delta_seconds\":"); sh39_benchmark_portfolio_number(report, candidate_seconds - direct_seconds);
    d_put(report, ",\"samples\":{\"direct\":");
    sh39_benchmark_portfolio_aggregate(report, direct, image_hash, direct_seconds, direct_private, direct_working, direct_job, direct_count, passed);
    d_put(report, ",\"candidate\":");
    sh39_benchmark_portfolio_aggregate(report, candidate, image_hash, candidate_seconds, candidate_private, candidate_working, candidate_job, candidate_count, passed);
    d_put(report, "},\"complete\":"); native_put_bool(report, passed); d_put_byte(report, 125);
    if !report.ok || !direct.ok || !candidate.ok {
        report.length = 0; report.ok = true;
        d_put(report, "{\"complete\":false,\"error\":\"bounded native pair report capacity exceeded\"}"); passed = false;
    }
    d_buffer_destroy(direct); d_buffer_destroy(candidate); return passed && report.ok;
}

unsafe bool sh39_benchmark_portfolio_pair_report(text filename, text candidate_hash, text baseline_hash,
    text fixture_hash, ref DBuffer preheat, ref DBuffer prime, ref DBuffer cold, ref DBuffer null_lane,
    text summary, bool complete, bool gain, f64 floor) {
    DBuffer report = d_buffer_create(33554432);
    d_put(report, "{\"schema\":\"openc.sh27.native_cache_pairs.v2\",\"implementation_language\":\"OpenC\",\"pair_order_policy\":\"alternating_fixed_lane_ordinal\",\"fixture\":\"medium\",\"ordinary_build\":true,\"observations_per_side\":5,\"comparison\":\"cold_publication_between_compilers\",\"inherited_processor_affinity_mask\":null,\"compiler_sha256\":");
    sh39_json_text(report, candidate_hash); d_put(report, ",\"baseline_compiler_sha256\":"); sh39_json_text(report, baseline_hash);
    d_put(report, ",\"fixture_catalog_sha256\":"); sh39_json_text(report, fixture_hash);
    d_put(report, ",\"preheat\":"); if preheat.length != 0 { d_put(report, d_buffer_text(preheat)); } else { d_put(report, "null"); }
    d_put(report, ",\"prime\":"); if prime.length != 0 { d_put(report, d_buffer_text(prime)); } else { d_put(report, "null"); }
    d_put(report, ",\"pairs\":{\"cold\":["); d_put(report, d_buffer_text(cold));
    d_put(report, "],\"null\":["); d_put(report, d_buffer_text(null_lane)); d_put(report, "]},\"summary\":"); d_put(report, summary);
    d_put(report, ",\"checks\":{\"cold_gain_above_null\":"); native_put_bool(report, complete && gain);
    d_put(report, "},\"null_floor_seconds\":"); sh39_benchmark_portfolio_number(report, floor);
    d_put(report, ",\"evidence_complete\":"); native_put_bool(report, complete);
    d_put(report, ",\"status\":"); sh39_put_status(report, complete && gain);
    d_put(report, ",\"error\":"); if complete { d_put(report, "null"); } else { sh39_json_text(report, "incomplete sample, guard, identity, or retention check"); }
    d_put(report, "}\n");
    bool bounded = report.ok;
    if !bounded {
        report.length = 0; report.ok = true;
        d_put(report, "{\"schema\":\"openc.sh27.native_cache_pairs.v2\",\"status\":\"FAIL\",\"evidence_complete\":false,\"error\":\"bounded native comparison report capacity exceeded\"}\n");
    }
    status written = file.write_text(filename, d_buffer_text(report)); bool passed = report.ok && written.ok;
    d_buffer_destroy(report); return passed && bounded;
}

unsafe bool sh39_benchmark_portfolio_pairs(text compiler, text baseline, text work, text filename, ref DBuffer compact) {
    DBuffer candidate_hash = d_buffer_create(65); DBuffer baseline_hash = d_buffer_create(65);
    DBuffer fixture_catalog = d_buffer_create(16384); DBuffer fixture_digest = d_buffer_create(65);
    text fixture = sh39_resources_join(work, "fixture");
    bool passed = sh39_library_mkdir(work) && cli_workflow_sha256(compiler, candidate_hash) &&
        cli_workflow_sha256(baseline, baseline_hash) && sh39_benchmark_portfolio_fixture(fixture, fixture_catalog);
    if passed { winmd_sha256_hex(fixture_catalog.data, fixture_catalog.length, fixture_digest); passed = fixture_digest.ok; }
    DBuffer image = d_buffer_create(65); DBuffer prime_image = d_buffer_create(65);
    DBuffer preheat = d_buffer_create(8388608); DBuffer prime = d_buffer_create(8388608);
    usize number = 0; usize groups = 0;
    if passed {
        number = number + 1;
        Sh39BenchmarkPortfolioSample heated = sh39_benchmark_portfolio_sample(compiler, fixture, work, number,
            false, 0, "", image, preheat); passed = heated.passed;
    }
    if passed {
        number = number + 1;
        Sh39BenchmarkPortfolioSample primed = sh39_benchmark_portfolio_sample(compiler, fixture, work, number,
            true, 0, d_buffer_text(image), prime_image, prime); passed = primed.passed; groups = primed.groups;
    }
    DBuffer cold = d_buffer_create(16777216); DBuffer null_lane = d_buffer_create(16777216);
    f64[31] cold_direct = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};
    f64[31] cold_candidate = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};
    f64[31] cold_delta = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};
    f64[31] null_direct = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};
    f64[31] null_candidate = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};
    f64[31] null_delta = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};
    f64[31] null_absolute = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};
    usize cold_count = 0; usize null_count = 0; usize cold_wins = 0; usize null_wins = 0; usize pair = 0;
    while passed && pair < 31 {
        usize lane = 0;
        while passed && lane < 2 {
            bool is_null = (pair + lane) % 2 == 1; f64 direct = 0.0; f64 candidate = 0.0;
            DBuffer row = d_buffer_create(16777216);
            passed = sh39_benchmark_portfolio_pair(compiler, baseline, fixture, work, pair, is_null, groups,
                d_buffer_text(image), number, direct, candidate, row);
            if is_null {
                if null_count != 0 { d_put_byte(null_lane, 44); } d_put(null_lane, d_buffer_text(row));
                null_direct[pair] = direct; null_candidate[pair] = candidate; null_delta[pair] = candidate - direct;
                null_absolute[pair] = candidate - direct; if candidate < direct { null_absolute[pair] = direct - candidate; null_wins = null_wins + 1; }
                null_count = null_count + 1;
            } else {
                if cold_count != 0 { d_put_byte(cold, 44); } d_put(cold, d_buffer_text(row));
                cold_direct[pair] = direct; cold_candidate[pair] = candidate; cold_delta[pair] = candidate - direct;
                if candidate < direct { cold_wins = cold_wins + 1; } cold_count = cold_count + 1;
            }
            passed = sh39_benchmark_portfolio_pair_report(filename, d_buffer_text(candidate_hash), d_buffer_text(baseline_hash),
                d_buffer_text(fixture_digest), preheat, prime, cold, null_lane, "{}", false, false, 0.0) && passed;
            d_buffer_destroy(row); lane = lane + 1;
        }
        pair = pair + 1;
    }
    DBuffer after = d_buffer_create(16384);
    bool unchanged = sh39_benchmark_portfolio_fixture_catalog(fixture, after) && sh39_library_same(after, fixture_catalog) &&
        sh39_hash_matches(compiler, d_buffer_text(candidate_hash)) && sh39_hash_matches(baseline, d_buffer_text(baseline_hash));
    bool removed = sh39_benchmark_portfolio_remove_tree(work, "fixture", 0);
    bool complete = passed && unchanged && removed && cold_count == 31 && null_count == 31 && number == 622;
    DBuffer summary = d_buffer_create(4096); f64 floor = 0.0; bool gain = false;
    if complete {
        floor = sh39_benchmark_portfolio_median(&null_absolute[0], 31);
        f64 delta = sh39_benchmark_portfolio_median(&cold_delta[0], 31);
        gain = sh39_benchmark_portfolio_gain(delta, floor, cold_wins, 31);
        d_put(summary, "{\"cold\":"); sh39_benchmark_portfolio_summary(summary, &cold_direct[0], &cold_candidate[0], &cold_delta[0], cold_wins);
        d_put(summary, ",\"null\":"); sh39_benchmark_portfolio_summary(summary, &null_direct[0], &null_candidate[0], &null_delta[0], null_wins); d_put_byte(summary, 125);
    } else { d_put(summary, "{}"); }
    bool retained = sh39_benchmark_portfolio_pair_report(filename, d_buffer_text(candidate_hash), d_buffer_text(baseline_hash),
        d_buffer_text(fixture_digest), preheat, prime, cold, null_lane, d_buffer_text(summary), complete, gain, floor);
    d_put(compact, "{\"status\":"); sh39_put_status(compact, complete && gain);
    d_put(compact, ",\"evidence_complete\":"); native_put_bool(compact, complete && retained);
    d_put(compact, ",\"checks\":{\"cold_gain_above_null\":"); native_put_bool(compact, complete && gain);
    d_put(compact, "},\"summary\":"); d_put(compact, d_buffer_text(summary));
    d_put(compact, ",\"null_floor_seconds\":"); sh39_benchmark_portfolio_number(compact, floor);
    d_put(compact, ",\"error\":"); if complete && retained { d_put(compact, "null"); } else { sh39_json_text(compact, "incomplete benchmark evidence"); } d_put_byte(compact, 125);
    sh28_platform_release_text(fixture); d_buffer_destroy(candidate_hash); d_buffer_destroy(baseline_hash);
    d_buffer_destroy(fixture_catalog); d_buffer_destroy(fixture_digest); d_buffer_destroy(after); d_buffer_destroy(image); d_buffer_destroy(prime_image);
    d_buffer_destroy(preheat); d_buffer_destroy(prime); d_buffer_destroy(cold); d_buffer_destroy(null_lane); d_buffer_destroy(summary);
    return complete && retained && removed && compact.ok;
}
