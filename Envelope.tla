---------------------------- MODULE Envelope ----------------------------
EXTENDS Ledger
\* Compare endpoints against every possible set of predecessors.
VARIABLES base,d,lo,hi
Others == {2,3}
Init == /\ base \in -1..1 /\ d \in [1..3 -> {-2,-1,1,2}]
        /\ lo \in -3..3 /\ hi \in lo..3
Next == UNCHANGED <<base,d,lo,hi>>
At(B) == base+d[1]+(IF 2 \in B THEN d[2] ELSE 0)+(IF 3 \in B THEN d[3] ELSE 0)
Low == At({j \in Others : d[j]<0})
High == At({j \in Others : d[j]>0})
Exact == (lo<=Low /\ (Fault="omitUpper" \/ High<=hi)) <=>
         (\A B \in SUBSET Others : lo<=At(B) /\ At(B)<=hi)
============================================================================
