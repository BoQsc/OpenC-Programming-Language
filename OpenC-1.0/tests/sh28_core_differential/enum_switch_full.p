enum Color{red,green,blue}
i32 code(Color color){switch color{case Color.red{return 1;}case Color.green{return 2;}case Color.blue{return 3;}}}
i32 main(){return code(Color.red)*100+code(Color.green)*10+code(Color.blue);}
