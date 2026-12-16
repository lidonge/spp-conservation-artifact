----------------------------- MODULE Ballot -----------------------------
EXTENDS Ledger
CONSTANT N
\* Outcomes indexed by arrival rank. 0 unknown, 1 success, 2 failure,
\* 3 non-receipt. Unknown takes a slot but never wins.
VARIABLE replies
Init == replies \in [1..N -> 0..3]
Next == UNCHANGED replies
V == IF N%2=1 THEN N ELSE N-1
Count(k,t) == Cardinality({j \in 1..k : replies[j]=t})
W(k) == {t \in 1..3 : Count(k,t)>V \div 2}
Answer == W(IF Fault="late" THEN N ELSE V)
Unique == Cardinality(Answer)<=1
NoLate == W(V)={} => Answer={}
Two == N=2 => Answer=({replies[1]} \ {0})
Example == N=4 /\ replies= <<1,2,3,1>> => Answer={}
\* For Prop. 8, each space k processes k last and takes all others.
\* Quantify over every possible choice of excluded last respondent per
\* command. Each applied set leaves X=0. Recipients each receive 0 or 1.
Stitch == N>=3 =>
    /\ \A k \in 1..N : (N-1)-Cardinality((1..N) \ {k})=0
    /\ \A g,last \in 1..N :
         LET voters == IF V=N THEN 1..N ELSE (1..N) \ {last}
         IN 2*Cardinality(voters \ {g})>V
    /\ (N-1)-N<0
=======================================================================
