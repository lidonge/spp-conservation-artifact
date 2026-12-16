---------------------------- MODULE Ledger ----------------------------
EXTENDS Integers, Sequences, FiniteSets, TLC
CONSTANTS Null, Fault
Free == <<Null,Null>>
Floor == <<0,Null>>
Inside(x,i) == /\ IF i[1]=Null THEN TRUE ELSE x>=i[1]
               /\ IF i[2]=Null THEN TRUE ELSE x<=i[2]
Add(x,y) == [r \in DOMAIN x |-> x[r]+y[r]]
Neg(x) == [r \in DOMAIN x |-> -x[r]]
Support(d) == {r \in DOMAIN d : d[r] # 0}
Total(x) == x[1]+x[2]+x[3]
Move(a,b,n) == [r \in 1..3 |-> (IF r=b THEN n ELSE 0)-(IF r=a THEN n ELSE 0)]
Fits(x,d,f) == \A r \in Support(d) : Inside(x[r]+d[r], f[r])
RECURSIVE Replay(_,_,_)
Replay(x,ds,h) == IF h= <<>> THEN x ELSE Replay(Add(x,ds[Head(h)]),ds,Tail(h))
RECURSIVE Legal(_,_,_,_)
Legal(x,ds,fs,h) == IF h= <<>> THEN TRUE ELSE
  /\ Fits(x,ds[Head(h)],fs[Head(h)])
  /\ Legal(Add(x,ds[Head(h)]),ds,fs,Tail(h))
=======================================================================
