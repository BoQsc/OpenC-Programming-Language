usize sh31_icon_count() { return 40; }
text sh31_icon_data(usize icon) {
    if icon<20 {return sh31_icon_data_0(icon);}
    if icon<40 {return sh31_icon_data_1(icon);}
    return "";
}
unsafe usize sh31_icon_bound(usize icon,usize field) {
    if icon>=sh31_icon_count() || field>=4 {return 0;}
    return sh31_octet("090a1e1c070821210707222308081f210709221f09121e1009081e1f0a0b1c1c090f1e1409061e230a091c1f0609241e0a071c2307082020140808200a081c21070b231a080b201a090f1e13070b221a070a221a080820210e0e131508092020060624240a0a1c1c07072222060c23190a0c1c1808091f1f0b0c1a1808091e1e09091e1e0b0a1a1e0c1518060c0c18190b081a200809201f0809201f09161e04",icon*8+field*2);
}
text sh31_icon_name(usize icon) {
    if icon==0 {return "add";}
    if icon==1 {return "app";}
    if icon==2 {return "association";}
    if icon==3 {return "bell";}
    if icon==4 {return "build";}
    if icon==5 {return "chevron";}
    if icon==6 {return "clear";}
    if icon==7 {return "close";}
    if icon==8 {return "code";}
    if icon==9 {return "copy";}
    if icon==10 {return "evaluate";}
    if icon==11 {return "explorer";}
    if icon==12 {return "file";}
    if icon==13 {return "find";}
    if icon==14 {return "more";}
    if icon==15 {return "new";}
    if icon==16 {return "open";}
    if icon==17 {return "output";}
    if icon==18 {return "program";}
    if icon==19 {return "project";}
    if icon==20 {return "reference";}
    if icon==21 {return "repl";}
    if icon==22 {return "run";}
    if icon==23 {return "save";}
    if icon==24 {return "settings";}
    if icon==25 {return "stop";}
    if icon==26 {return "success";}
    if icon==27 {return "ref-index";}
    if icon==28 {return "ref-forward";}
    if icon==29 {return "ref-app";}
    if icon==30 {return "ref-back";}
    if icon==31 {return "ref-search";}
    if icon==32 {return "ref-open";}
    if icon==33 {return "ref-topics";}
    if icon==34 {return "ref-more";}
    if icon==35 {return "ref-close";}
    if icon==36 {return "ref-page";}
    if icon==37 {return "ref-link";}
    if icon==38 {return "ref-ready";}
    if icon==39 {return "ref-grip";}
    return "";
}
