import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
status written=file.write_text("copy-source.txt","copy Україна 🙂"); if !written.ok {return 1;}
status copied=file.copy("copy-source.txt","copy-target.txt",false,4096); if !copied.ok {return 2;}
text first; status first_read=file.read_text("copy-target.txt",out first); if !first_read.ok {return 3;} io.println(first);
status no_replace=file.copy("copy-source.txt","copy-target.txt",false,4096); io.print(!no_replace.ok); io.print(" ");
text preserved; status preserved_read=file.read_text("copy-target.txt",out preserved); if !preserved_read.ok {return 4;} io.print(text.equal(preserved,"copy Україна 🙂")); io.println("");
status limited=file.copy("copy-source.txt","copy-target.txt",true,1); io.print(!limited.ok); io.print(" ");
text bounded; status bounded_read=file.read_text("copy-target.txt",out bounded); if !bounded_read.ok {return 5;} io.print(text.equal(bounded,"copy Україна 🙂")); io.println("");
status same=file.copy("copy-source.txt","./copy-source.txt",true,4096); io.print(!same.ok); io.print(" ");
text unchanged; status unchanged_read=file.read_text("copy-source.txt",out unchanged); if !unchanged_read.ok {return 6;} io.print(text.equal(unchanged,"copy Україна 🙂")); io.println("");
status changed=file.write_text("copy-source.txt","replacement 世界🙂"); if !changed.ok {return 7;}
status replaced=file.copy("copy-source.txt","copy-target.txt",true,4096); if !replaced.ok {return 8;}
text last; status last_read=file.read_text("copy-target.txt",out last); if !last_read.ok {return 9;} io.println(last);
return 0;
}
