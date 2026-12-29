import system.text;

usize sh39_semantic_count(text gate) {
    if gate == "switch" { return 12; }
    if gate == "slice-ranges" { return 14; }
    if gate == "compound-assignments" { return 49; }
    if gate == "ref-values" { return 51; }
    if gate == "initialization" { return 12; }
    if gate == "reachability" { return 30; }
    return 0;
}

text sh39_semantic_digest(text gate) {
    if gate == "switch" { return "5536390f87e4a47ae88b5a1235aa2848977336864f30b02e32bdc738f1190d6f"; }
    if gate == "slice-ranges" { return "cd15b649d83e4ea1edb3fd28879192acad206fb3c006ceef661b790b88c358ec"; }
    if gate == "compound-assignments" { return "1c566dc9cbdf374a2b7f14ae7acaff39887eb3a2c0441885d84335561e740b6c"; }
    if gate == "ref-values" { return "5be36a8dc4fe6efbbf16c7f0cfb7ab5e673c7792415b6f6121cbdae27cdc1492"; }
    if gate == "initialization" { return "fdf41d63c5648d1c5de2b16b252c1c0d96ff3fe8c7545b21179de2b743e19a49"; }
    if gate == "reachability" { return "65cced35b5fa3dceeecb95da65099894ecee9c17fe883bef6b01c7c44e7f1229"; }
    return "";
}
