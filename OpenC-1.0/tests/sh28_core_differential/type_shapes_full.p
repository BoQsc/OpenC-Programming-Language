struct P{i32 x;}
i32 f(ref P a,ref const P b,ptr P c,optional P d,P[] e){storage P s;ref P local=construct(s,P{x=3});scope destroy(local);if !d.present{return 0;}a.x=a.x+1;if b.x!=4{return 101;}if d.value.x!=5{return 102;}if e[0].x!=3{return 103;}if local.x!=3{return 104;}return a.x;}
unsafe i32 main(){P a=P{x=1};P b=P{x=4};P[1] values={P{x=3}};optional P d=P{x=5};return f(a,b,&a,d,values);}
