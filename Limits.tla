----------------------------- MODULE Limits -----------------------------
EXTENDS Ledger
\* Two paths, one canonical position. Identities abstract role resolution.
VARIABLES obj, floors, accepted
Init == /\ obj \in {<<1,1>>,<<1,2>>} /\ floors \in {<<0,5>>,<<5,0>>}
        /\ accepted=Null
Key(o) == IF Fault="identity" THEN o ELSE 1
Applicable == {j \in 1..2 : Key(obj[j])=Key(obj[1])}
Next == \/ /\ accepted=Null
           /\ accepted'=(\A j \in (IF Fault="first" THEN {1} ELSE Applicable) : 6-2>=floors[j])
           /\ UNCHANGED <<obj,floors>>
        \/ UNCHANGED <<obj,floors,accepted>>
Intersect == accepted#TRUE
============================================================================
