----------------------------- MODULE Interval -----------------------------
EXTENDS Ledger
\* One coordinate of Thm 9. Enumerate a nonempty tentative set of
\* up to three registered users. Zero here denotes absence, not a leg.
VARIABLES base, ds, i, users
T == {g \in 1..3 : ds[g]#0}
P == base+ds[1]+ds[2]+ds[3]
Valid(x) == Inside(x,i) /\ (Fault#"hole" \/ x#0)
Init ==
  /\ base \in -3..3
  /\ ds \in [1..3 -> -2..2]
  /\ T#{}
  /\ Fault="mixed" \/ (\A a,b \in T : ds[a]*ds[b]>0)
  /\ users \in Cardinality(T)..3
  /\ i \in {Free,Floor,<<Null,0>>,<<-2,2>>,<<1,1>>,<<-3,-1>>,<<1,3>>}
  /\ Valid(P)
  /\ users=1 \/ Fault="outside" \/ Valid(base)
Next == UNCHANGED <<base,ds,i,users>>
Publish == \A g \in T : Valid(base+ds[g])
Withdraw == Cardinality(T)>1 => \A g \in T : Valid(P-ds[g])
=======================================================================
