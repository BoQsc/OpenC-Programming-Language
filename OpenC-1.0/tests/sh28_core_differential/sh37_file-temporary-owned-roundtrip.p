import system.io;
import system.file;
import system.memory;
import system.process;
import system.text;

i32 main() {
text selected="";
{
file.File owner; text candidate; status created=file.temporary(".",out owner,out candidate); if !created.ok {return 1;}
scope file.close(owner); status written=file.write_all(owner,"temporary 世界🙂"); if !written.ok {return 2;}
status flushed=file.flush(owner); if !flushed.ok {return 3;} selected=candidate;
}
status moved=file.rename(selected,"temporary-result.txt",false); if !moved.ok {return 4;}
text value; status loaded=file.read_text("temporary-result.txt",out value); if !loaded.ok {return 5;} io.println(value);
return 0;
}
