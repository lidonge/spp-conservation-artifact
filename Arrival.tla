---------------------------- MODULE Arrival ----------------------------
EXTENDS Ledger
CONSTANT N
S == 1..N
G == 1..N
Base == <<N-1,0,0>>
D == <<Move(1,2,1),Move(1,3,1),Move(1,2,1)>>
F == [g \in G |-> <<Floor,Free,Free>>]
VARIABLES b, applied, seen, arrival, voted
vars == <<b,applied,seen,arrival,voted>>
Init == /\ b=[s \in S |-> Base] /\ applied=[s \in S |-> {}]
        /\ seen=applied /\ arrival=[s \in S |-> <<>>] /\ voted={}
Receive(s,g) ==
  /\ g \notin seen[s]
  /\ LET d == IF Fault="dynamic" /\ g=1 THEN Move(1,2,b[s][1] \div 2) ELSE D[g]
         ok == Fits(b[s],d,F[g]) \/ Fault="skip"
     IN /\ b'=IF ok THEN [b EXCEPT ![s]=Add(@,d)] ELSE b
        /\ applied'=IF ok THEN [applied EXCEPT ![s]=@ \cup {g}] ELSE applied
        /\ arrival'=IF ok THEN [arrival EXCEPT ![s]=Append(@,g)] ELSE arrival
  /\ seen'=[seen EXCEPT ![s]=@ \cup {g}]
  /\ UNCHANGED voted
Duplicate(s,g) ==
  /\ Fault="double" /\ g \in applied[s] /\ Fits(b[s],D[g],F[g])
  /\ b'=[b EXCEPT ![s]=Add(@,D[g])]
  /\ UNCHANGED <<applied,seen,arrival,voted>>
All == \A s \in S : seen[s]=G
Voters == IF N%2=1 THEN {S} ELSE {S \ {s} : s \in S}
Vote ==
  /\ All /\ voted={}
  /\ \E v \in [G -> Voters] :
     voted'={g \in G : 2*Cardinality({s \in v[g] : g \in applied[s]})>Cardinality(v[g])}
  /\ UNCHANGED <<b,applied,seen,arrival>>
Next == \/ \E s \in S, g \in G : Receive(s,g) \/ Duplicate(s,g)
        \/ Vote \/ (All /\ UNCHANGED vars)
Term(g,B) == IF g \in B THEN D[g] ELSE <<0,0,0>>
State(B) == Add(Base,Add(Term(1,B),Add(Term(2,B),Term(3,B))))
SumSet == \A s \in S : b[s]=State(applied[s])
ArrivalLegal == \A s \in S : Legal(Base,D,F,arrival[s])
Order(B) == {h \in [1..Cardinality(B) -> B] : {h[j] : j \in DOMAIN h}=B}
Possible(B) == \E h \in Order(B) : Legal(Base,D,F,h)
History == \A s \in S : Possible(applied[s])
MajoritySafe == Possible(voted) \/ State(voted)[1]>=0
EqualSets == \A s,t \in S : applied[s]=applied[t] => b[s]=b[t]
Primary == Possible(applied[1]) /\ State(applied[1])=b[1]
=======================================================================
