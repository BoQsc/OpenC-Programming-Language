import system.path;
import system.io;
i32 main(){text normalized=path.normalize("alpha/../beta");text directory=path.directory("alpha/beta");io.println(normalized);io.println(directory);io.print(path.absolute("C:\\alpha"));io.println("");return 0;}
