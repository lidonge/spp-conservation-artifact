---------------------------- MODULE Recovery ----------------------------
EXTENDS Ledger
CONSTANT Backend
\* All backends enforce G. qFree and jdbc have no extra physical floor.
\* patchedQ/J test a second limit. omitted means a known unrestricted
\* recipient. missingQ/J represent unavailable original evidence.
Q == Backend \in {"qFloor","qFree","patchedQ","missingQ"}
Evidence == Backend \notin {"missingJ","missingQ"}
Base == <<2,0,1>>
D == <<Move(1,2,2),Move(2,3,2),Move(3,2,2)>>
H == <<Floor,IF Backend \in {"omitted","qFloor"} THEN Free ELSE Floor,Free>>
R == CASE Backend="qFloor" -> <<Free,Floor,Free>>
       [] Backend \in {"patchedQ","patchedJ"} -> <<Free,<<-1,3>>,Free>>
       [] OTHER -> <<Free,Free,Free>>
G(x,d) == Fits(x,d,H) /\ Fits(x,d,R)
VARIABLES b, log, rev, row, phase, later, conflict, event, before
vars == <<b,log,rev,row,phase,later,conflict,event,before>>
Init == /\ b=Base /\ log= <<"new","new","new">> /\ rev= <<"new","new">>
        /\ row=0 /\ phase="start" /\ later=FALSE /\ conflict=FALSE
        /\ event="init" /\ before=Base
Refusal == IF Q THEN "refused" ELSE "new"
Forward(i) ==
  /\ log[i]="new" /\ (i#1 \/ phase="start")
  /\ LET pass == Fits(b,D[i],H) /\ Fits(b,D[i],R)
     IN /\ log'=[log EXCEPT ![i]=IF pass THEN "ok" ELSE Refusal]
        /\ b'=IF pass THEN Add(b,D[i]) ELSE b
        /\ phase'=IF i=1 /\ pass THEN "paid" ELSE phase
        /\ event'=IF pass THEN "commit" ELSE "reject"
  /\ before'=b /\ UNCHANGED <<rev,row,later,conflict>>
\* LOCAL rollback (staged payment and row), or later ordinary phase failure.
Ordinary ==
  /\ UNCHANGED <<log,rev>> /\ before'=b
  /\ \/ /\ phase="start" /\ log[1]="new" /\ phase'="rollback"
        /\ b'=IF Fault="local" THEN Add(b,D[1]) ELSE b
        /\ event'="rollback" /\ UNCHANGED <<row,later,conflict>>
     \/ /\ phase="paid" /\ phase'="written" /\ row'=1 /\ b'=b
        /\ event'="ordinary" /\ UNCHANGED <<later,conflict>>
     \/ /\ phase="written" /\ ~later /\ later'=TRUE /\ row'=2
        /\ event'="other" /\ UNCHANGED <<b,phase,conflict>>
     \/ /\ phase \in {"paid","written"} /\ phase'="failed"
        /\ conflict'=(row=2) /\ row'=IF row=2 /\ Fault#"blind" THEN 2 ELSE 0
        /\ event'="recover" /\ UNCHANGED <<b,later>>
OriginalOk == log[1]="ok" /\ phase="failed"
Can == Evidence /\ G(b,Neg(D[1]))
Reversed == \E j \in 1..2 : rev[j]="ok"
Reverse(j) ==
  /\ OriginalOk /\ Evidence /\ rev[j]="new"
  /\ j=1 \/ ((Q \/ Fault="fresh") /\ rev[1]#"new")
  /\ ~Reversed \/ Fault="fresh"
  /\ LET pass == Can \/ Fault="unchecked"
     IN /\ rev'=[rev EXCEPT ![j]=IF pass THEN "ok" ELSE Refusal]
        /\ b'=IF pass THEN (IF Fault="snapshot" THEN Base ELSE Add(b,Neg(D[1]))) ELSE b
        /\ event'=IF pass THEN "reverse" ELSE "refuse"
  /\ before'=b /\ UNCHANGED <<phase,log,row,later,conflict>>
Missing ==
  /\ OriginalOk /\ ~Evidence
  /\ event'="recoveryError" /\ before'=b
  /\ UNCHANGED <<b,log,rev,row,phase,later,conflict>>
LocalCommit ==
  /\ phase="start" /\ log[1]="new" /\ Fits(b,D[1],H) /\ Fits(b,D[1],R)
  /\ phase'="local" /\ row'=1 /\ log'=[log EXCEPT ![1]="ok"]
  /\ event'="commit" /\ before'=b /\ b'=Add(b,D[1])
  /\ UNCHANGED <<rev,later,conflict>>
Dup ==
  /\ log[1]#"new" /\ event \notin {"dup","cachedNo","cachedYes"}
  /\ event'=(IF Reversed THEN "cachedYes" ELSE IF rev[1]="refused" THEN "cachedNo" ELSE "dup") /\ before'=b
  /\ b'=IF Fault="retry" /\ Reversed THEN Add(b,Neg(D[1])) ELSE b
  /\ UNCHANGED <<phase,log,rev,row,later,conflict>>
Next == Missing \/ LocalCommit \/ Ordinary \/ Dup \/ (\E i \in 1..3 : Forward(i))
        \/ (\E j \in 1..2 : Reverse(j)) \/ UNCHANGED vars
Actual(i) == IF log[i]="ok" THEN D[i] ELSE <<0,0,0>>
Others == Add(Actual(2),Actual(3))
Preserve == b=Add(IF Reversed THEN Base ELSE Add(Base,Actual(1)),Others)
AtMostOnce == ~(rev[1]="ok" /\ rev[2]="ok")
Frame == event \in {"refuse","reject","dup","cachedNo","cachedYes","rollback","recover","recoveryError"} => b=before
Inverse == event="reverse" =>
  /\ b=Add(before,Neg(D[1])) /\ Fits(before,Neg(D[1]),R)
  /\ Evidence /\ Fits(before,Neg(D[1]),H)
Rows == /\ later => row=2
        /\ phase="local" => row=1 /\ log[1]="ok"
        /\ phase="failed" => conflict=later /\ (later \/ row=0)
        /\ phase="rollback" => row=0 /\ log[1]="new"
Conserved == Total(b)=Total(Base)
FailClosed == ~Evidence => rev= <<"new","new">>
NoError == event#"recoveryError"
Nonnegative == Reversed => b[2]>=0
NoRefusal == event#"refuse"
NoFreshSuccess == ~(rev[1]="refused" /\ rev[2]="ok")
NoCachedRefusal == ~(rev[1]="refused" /\ Can /\ event="cachedNo")
=======================================================================
