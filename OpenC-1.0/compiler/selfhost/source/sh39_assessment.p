import system.text;

text sh39_assessment_schema() { return "openc.sh39.assessment_policy.v2"; }

bool sh39_assessment_accept(bool complete, bool threshold, bool advisory) {
    return complete && (threshold || advisory);
}

unsafe void sh39_assessment_json(ref DBuffer report) {
    d_put(report, ",\"assessment_policy\":"); cli_json_text(report, sh39_assessment_schema());
    d_put(report, ",\"comparative_thresholds_advisory\":true,\"missing_evidence_advisory\":false,\"absolute_resource_limits_advisory\":false,\"historical_certificates_rewritten\":false");
}

unsafe bool sh39_assessment_contracts() {
    usize combination = 0;
    while combination < 128 {
        bool measured = (combination & 1) != 0;
        bool identities = (combination & 2) != 0;
        bool outputs = (combination & 4) != 0;
        bool guards = (combination & 8) != 0;
        bool unchanged = (combination & 16) != 0;
        bool threshold = (combination & 32) != 0;
        bool advisory = (combination & 64) != 0;
        bool complete = measured && identities && outputs && guards && unchanged;
        bool expected = false;
        if measured && identities && outputs && guards && unchanged { if threshold || advisory { expected = true; } }
        if sh39_assessment_accept(complete, threshold, advisory) != expected { return false; }
        combination = combination + 1;
    }
    DBuffer report = d_buffer_create(1024); d_put(report, "{"); d_put(report, "\"test\":true"); sh39_assessment_json(report); d_put_byte(report, 125);
    bool passed = report.ok && sh39_json_valid(d_buffer_text(report)) && sh39_library_field(d_buffer_text(report), "assessment_policy") == sh39_assessment_schema() &&
        sh39_library_raw(d_buffer_text(report), "comparative_thresholds_advisory") == "true" && sh39_library_raw(d_buffer_text(report), "missing_evidence_advisory") == "false" && sh39_library_raw(d_buffer_text(report), "absolute_resource_limits_advisory") == "false";
    d_buffer_destroy(report); return passed;
}
