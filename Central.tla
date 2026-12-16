---------------------------- MODULE Central ----------------------------
EXTENDS Ledger
CONSTANT Case
T == 1..3
A == 1..4
Base == IF Case="read" THEN <<2,3,0,0>> ELSE <<4,0,0,0>>
\* Command 3 reads position 1 without writing it. The early-unlock
\* variant releases after evaluation. In the cycle variant a transaction
\* holds its first command's locks when it requests the next command's.
\* For cycle only, 5 and 6 are additional lock keys. Each consecutive
\* pair is sorted. The witness needs only the lock prefixes.
Plan == CASE Fault="cycle" -> << <<1,4,2,5>>, <<2,5,3,6>>, <<3,6,1,4>> >>
          [] Case="read" -> << <<1,4>>, <<1,4>>, IF Fault="omit" THEN <<2,3>> ELSE <<1,2,3>> >>
          [] OTHER -> << <<1,2>>, <<1,2>>, <<2,3>> >>
Amount(x,t) == IF t=3 THEN (IF Case="read" THEN x[1] ELSE 1)
               ELSE IF Case="fixed" THEN 3 ELSE x[1] \div 2
Delta(x,t) == LET n == Amount(x,t) IN
    IF t=3 THEN <<0,-n,n,0>> ELSE IF Case="read" THEN <<-n,0,0,n>> ELSE <<-n,n,0,0>>
LIMIT == <<Floor,Floor,<<Null,3>>,Free>>
VARIABLES pc, held, pending, bal, journal
vars == <<pc,held,pending,bal,journal>>
Init == /\ pc=[t \in T |-> "lock"] /\ held=[t \in T |-> {}]
        /\ pending=[t \in T |-> <<0,0,0,0>>] /\ bal=Base /\ journal= <<>>
More(t) == pc[t]="lock" /\ Cardinality(held[t])<Len(Plan[t])
Need(t) == Plan[t][1+Cardinality(held[t])]
Wait(t,u) == More(t) /\ Need(t) \in held[u]
Lock(t) ==
  /\ More(t) /\ \A u \in T : ~Wait(t,u)
  /\ held'=[held EXCEPT ![t]=@ \cup {Need(t)}]
  /\ UNCHANGED <<pc,pending,bal,journal>>
Eval(t) ==
  /\ pc[t]="lock" /\ ~More(t)
  /\ LET d == Delta(bal,t)
         yes == Fits(bal,d,LIMIT)
     IN /\ pending'=[pending EXCEPT ![t]=d]
        /\ pc'=[pc EXCEPT ![t]=IF yes THEN "ready" ELSE "done"]
        /\ held'=IF ~yes \/ Fault="early" THEN [held EXCEPT ![t]={}] ELSE held
  /\ UNCHANGED <<bal,journal>>
Finish(t,commit) ==
  /\ pc[t]="ready"
  /\ pc'=[pc EXCEPT ![t]="done"] /\ held'=[held EXCEPT ![t]={}]
  /\ bal'=IF commit THEN Add(bal,pending[t]) ELSE bal
  /\ journal'=IF commit THEN Append(journal,<<t,pending[t]>>) ELSE journal
  /\ UNCHANGED pending
Next == \/ \E t \in T : Lock(t) \/ Eval(t) \/ Finish(t,TRUE) \/ Finish(t,FALSE)
        \/ /\ \A t \in T : pc[t]="done"
           /\ UNCHANGED vars
RECURSIVE Serial(_,_)
Serial(x,j) == IF j= <<>> THEN x=bal ELSE
  LET t == Head(j)[1]
      d == Delta(x,t)
  IN /\ d=Head(j)[2] /\ Fits(x,d,LIMIT)
     /\ Serial(Add(x,d),Tail(j))
CommitOrder == Serial(Base,journal)
NoCycle == /\ ~\E t,u \in T : Wait(t,u) /\ Wait(u,t)
           /\ ~\E t,u,v \in T : Wait(t,u) /\ Wait(u,v) /\ Wait(v,t)
NoOverdraw == bal[1]>=0 /\ bal[2]>=0
Conserved == Total(bal)+bal[4]=Total(Base)+Base[4]
=======================================================================
