----------------------------- MODULE Vote -----------------------------
EXTENDS Ledger
CONSTANTS Case, N
S == 1..N
G == 1..3
A == 1..3
X == CASE Case="interval" -> 10 [] Case="mirror" -> 6
       [] Case \in {"credit","finance","cancel"} -> 0
       [] Case="book" -> 100 [] Case="hole" -> 3 [] OTHER -> 2
Start == <<X,0,0>>
D == CASE Case="credit" -> <<Move(2,1,5),Move(3,1,1),Move(1,2,1)>>
       [] Case="mirror" -> <<Move(1,2,5),Move(1,3,1),Move(2,1,1)>>
       [] Case="interval" -> <<Move(1,2,5),Move(1,3,5),Move(2,1,1)>>
       [] Case="finance" -> <<Move(2,1,1),Move(1,3,1),Move(3,1,1)>>
       [] Case="cancel" -> <<Move(2,1,1),Move(1,2,1),Move(1,3,1)>>
       [] Case="book" -> <<Move(1,2,80),Move(1,3,50),Move(3,2,1)>>
       [] Case="split" -> <<Add(Move(1,2,1),Move(1,3,1)),Move(1,2,1),Move(1,3,1)>>
       [] Case="hole" -> <<Move(1,2,2),Move(1,3,1),Move(1,2,2)>>
       [] OTHER -> <<Move(1,2,1),Move(1,3,1),Move(1,2,1)>>
I == [g \in G |-> [a \in A |-> CASE
       a=1 /\ (Case="credit" \/ (Case="interval" /\ g=1)) -> <<5,Null>>
    [] a=1 /\ Case="mirror" -> <<Null,1>>
    [] a=1 \/ Case="cancel" \/ Case="book" -> Floor
    [] Case="split" -> <<Null,2>>
    [] OTHER -> Free]]
Ok(x,g) == Fits(x,D[g],I[g]) /\ (Fault#"gap" \/ x[1]+D[g][1]#2)
VARIABLES phase, reply, c, p, hist
vars == <<phase,reply,c,p,hist>>
\* 0 outstanding, 1 applied, 2 refused. After ballot, reply tracks
\* presence while the frozen proposal lives in phase.
Blank == [s \in S |-> 0]
Init == /\ phase=[g \in G |-> "new"] /\ reply=[g \in G |-> Blank]
        /\ c=[s \in S |-> Start] /\ p=c /\ hist= <<>>
Users(a) == {g \in G : a \in Support(D[g]) /\ (phase[g]="stage" \/ (Fault#"release" /\ phase[g] \in {"yes","no","unwind"}))}
Tent(s,a) == {g \in Users(a) : reply[g][s]=1}
Common(g,h,a) == /\ (Fault="mixed" \/ D[g][a]*D[h][a]>0)
                 /\ (Fault="different" \/ I[g][a]=I[h][a])
Idle(g) == \A a \in Support(D[g]) : Users(a)={}
Register(g) ==
  /\ phase[g]="new"
  /\ \A a \in Support(D[g]) :
       \A h \in Users(a) :
         /\ Common(g,h,a)
         /\ Fault="outside" \/ \A s \in S : Inside(c[s][a],I[g][a])
  /\ phase'=[phase EXCEPT ![g]="stage"]
  /\ UNCHANGED <<reply,c,p,hist>>
Stage(g,s) ==
  /\ phase[g]="stage" /\ reply[g][s]=0
  /\ LET pass == Ok(p[s],g) IN
       /\ reply'=[reply EXCEPT ![g][s]=IF pass THEN 1 ELSE 2]
       /\ p'=IF pass THEN [p EXCEPT ![s]=IF Fault="debitOnly" THEN [@ EXCEPT ![1]=p[s][1]+D[g][1]] ELSE Add(@,D[g])] ELSE p
  /\ UNCHANGED <<phase,c,hist>>
\* Any one space may be the last respondent for an even ballot.
Voters == IF N%2=1 THEN {S} ELSE {S \ {s} : s \in S}
Decide(g) ==
  /\ phase[g]="stage" /\ \A s \in S : reply[g][s]#0
  /\ \E v \in Voters :
      phase'=[phase EXCEPT ![g]=IF 2*Cardinality({s \in v : reply[g][s]=1})>Cardinality(v)
                                  THEN "yes" ELSE "no"]
  /\ UNCHANGED <<reply,c,p,hist>>
Want(g) == IF phase[g]="yes" THEN 1 ELSE 2
Unwind(g,s) ==
  /\ phase[g]="unwind" /\ reply[g][s]=1
  /\ p'=IF Fault="leak" THEN p ELSE [p EXCEPT ![s]=Add(@,Neg(D[g]))]
  /\ reply'=[reply EXCEPT ![g][s]=2]
  /\ UNCHANGED <<c,hist,phase>>
Release(g) ==
  /\ phase[g]="unwind" /\ \A s \in S : reply[g][s]#1
  /\ phase'=[phase EXCEPT ![g]="retry"] /\ reply'=[reply EXCEPT ![g]=Blank]
  /\ UNCHANGED <<p,c,hist>>
Correct(g,s) ==
  /\ phase[g] \in {"yes","no"} /\ reply[g][s]#Want(g)
  /\ LET redo == phase[g]="yes"
         y == Add(p[s],IF redo THEN D[g] ELSE Neg(D[g]))
     IN IF (IF redo THEN Ok(p[s],g) ELSE Fits(p[s],Neg(D[g]),I[g]))
        THEN /\ p'=[p EXCEPT ![s]=y]
             /\ reply'=[reply EXCEPT ![g][s]=Want(g)]
             /\ UNCHANGED phase
        ELSE /\ UNCHANGED <<p,reply>>
             /\ phase'=[phase EXCEPT ![g]="unwind"]
  /\ UNCHANGED <<c,hist>>
Finish(g) ==
  /\ phase[g] \in {"yes","no"}
  /\ Fault="proposal" \/ \A s \in S : reply[g][s]=Want(g)
  /\ LET yes == phase[g]="yes" IN
       /\ c'=[s \in S |-> IF yes /\ (Fault#"partial" \/ s=1)
                            THEN Add(c[s],D[g]) ELSE c[s]]
       /\ hist'=IF yes THEN Append(hist,g) ELSE hist
       /\ phase'=[phase EXCEPT ![g]=IF yes THEN "done" ELSE "declined"]
  /\ reply'=[reply EXCEPT ![g]=Blank]
  /\ UNCHANGED p
\* Exclusive retry or optional generic fallback, compressed into one
\* action. Idle + stable replicas => unanimous. No fairness assumed.
Exclusive(g) ==
  /\ phase[g] \in {"retry","declined"} /\ Idle(g)
  /\ LET yes == Ok(c[1],g) IN
       /\ c'=[s \in S |-> IF yes THEN Add(c[s],D[g]) ELSE c[s]]
       /\ p'=[s \in S |-> IF yes THEN Add(p[s],D[g]) ELSE p[s]]
       /\ hist'=IF yes THEN Append(hist,g) ELSE hist
  /\ phase'=[phase EXCEPT ![g]="done"] /\ UNCHANGED reply
Next == \/ \E g \in G : Register(g) \/ Release(g) \/ Decide(g) \/ Finish(g) \/ Exclusive(g)
                         \/ \E s \in S : Stage(g,s) \/ Correct(g,s) \/ Unwind(g,s)
        \/ /\ \A g \in G : phase[g]="done"
           /\ UNCHANGED vars
Conserve == \A s \in S : Total(c[s])=Total(Start) /\ Total(p[s])=Total(Start)
Agree == \A s \in S : c[s]=c[1]
Witness == /\ Legal(Start,D,I,hist) /\ Replay(Start,D,hist)=c[1]
           /\ Fault="gap" => \A j \in 1..Len(hist) : Replay(Start,D,SubSeq(hist,1,j))[1]#2
Part(s,g,a) == IF reply[g][s]=1 THEN D[g][a] ELSE 0
Accounting == \A s \in S, a \in A :
  p[s][a]=c[s][a]+Part(s,1,a)+Part(s,2,a)+Part(s,3,a)
Local == \A s \in S, a \in A :
  /\ \A g \in Users(a), h \in Users(a) : D[g][a]*D[h][a]>0 /\ I[g][a]=I[h][a]
  /\ \A g \in Tent(s,a) : Inside(p[s][a],I[g][a])
  /\ Cardinality(Users(a))>=2 => \A g \in Users(a) : Inside(c[s][a],I[g][a])
Registered == \A g \in G, s \in S : reply[g][s]=1 => \A a \in Support(D[g]) : g \in Users(a)
NoOverlap == ~(phase[1]="unwind" /\ reply[1][1]=2 /\ reply[1][2]=1 /\ phase[2]="declined")
NoCancel == hist= <<>>
NoThree == Len(hist)<3
NoVetoRetry == ~(phase[1]="retry" /\ phase[2]="no")
NoDirect == ~(hist= <<1>> /\ phase[2]="declined" /\ phase[3]="new" /\ c[1][1]=20)
=======================================================================
