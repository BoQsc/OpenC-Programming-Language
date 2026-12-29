i32 main(){i32[3] a={1,2,3};i32[] s=a[..];s[2]=9;return a[2]+cast(i32,s.length);}

