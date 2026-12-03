import system.io;
resource Token { usize id=0; }
Token make(){return Token{id=7};}
void token_destroy(own Token token){io.print(token.id);io.println("");}
usize view(ref const Token token){return token.id;}
i32 main(){Token token=make();scope token_destroy(token);io.print(view(token));io.println("");return 0;}
