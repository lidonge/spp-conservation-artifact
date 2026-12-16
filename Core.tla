---------------------------- MODULE Core ----------------------------
EXTENDS Ledger
\* Asset groups {1,2,3} and {4,5}. Repeated legs have occurrence indices.
A == 1..5
Start == <<2,1,0,2,0>>
Zero == [r \in A |-> 0]
VARIABLES kind, n, remote, b, stage, pc, outcome
vars == <<kind,n,remote,b,stage,pc,outcome>>
Init == /\ kind \in {"fx","repeat","refund","snapshot","alias","loop","other","cancel","zero","transit","aliasOnly","aliasZero"}
        /\ n \in {Null,-1,0,1,2,3} /\ remote \in BOOLEAN
        /\ (Fault="perLeg" => n=1) /\ (Fault="omitDebit" => kind="refund" /\ n=0)
        /\ b=Start /\ stage=Zero /\ pc=1 /\ outcome="open"
\* E-Xfer input templates. 99 is the expression read(position 2).
First == CASE kind="other" -> <<4,5,1>>
           [] kind="aliasOnly" -> <<1,1,1>>
           [] kind="aliasZero" -> <<1,2,0>>
           [] kind="refund" -> <<1,2,3>>
           [] kind="zero" -> <<1,2,0>>
           [] kind="cancel" -> <<1,2,2>>
           [] Fault="cross" -> <<1,5,1>>
           [] OTHER -> <<1,2,1>>
Second == CASE kind="repeat" -> <<1,2,n>>
            [] kind="fx" -> <<4,5,2>>
            [] kind="transit" -> <<3,1,1>>
            [] kind="refund" -> <<3,1,n>>
            [] kind="snapshot" -> <<2,3,99>>
            [] kind \in {"alias","aliasOnly","aliasZero"} -> <<1,1,n>>
            [] kind="loop" -> <<2,3,n>>
            [] kind="other" -> <<4,5,n>>
            [] kind="cancel" -> <<2,1,2>>
            [] OTHER -> <<1,3,n>>
Legs == <<First,Second>>
Value(l,x) == IF l[3]=99 THEN x[2] ELSE l[3]
Bad(l) == IF l[3]=Null THEN TRUE ELSE l[3]<0 \/ (~remote /\ l[1]=l[2])
\* remote selects a fixed aggregate plan for these finite templates.
Alias(l) == l[1]=l[2]
Positive(l) == IF Alias(l) \/ l[3]=Null THEN FALSE ELSE Value(l,Start)>0
PureAlias == (Alias(First) \/ Alias(Second)) /\ ~Positive(First) /\ ~Positive(Second)
Step(l,x) == [r \in A |-> (IF l[2]=r THEN Value(l,x) ELSE 0)
                         -(IF l[1]=r THEN Value(l,x) ELSE 0)]
Potential == {First[1],Second[1]} \cup (IF kind="loop" THEN {3} ELSE {})
Declared == IF Fault="missing" THEN Potential \ {2} ELSE Potential
\* 3 has explicit [null,null]. A second spelling of 1 contributes a
\* tighter lower bound for repeat. Position 2 also has a backend cap.
H == <<IF kind \in {"cancel","transit"} THEN <<3,Null>> ELSE Floor,Floor,Free,Floor,Free>>
R == <<Free,<<Null,4>>,Free,Free,<<Null,2>>>>
Extra(x) == kind#"repeat" \/ x[1]>=1
Good(x,r) == Inside(x[r],H[r]) /\ Inside(x[r],R[r]) /\ (r#1 \/ Extra(x))
Recorded(d) == IF remote THEN Support(d) ELSE {First[1],First[2],Second[1],Second[2]}
D == IF Fault="omitDebit" THEN Recorded(stage) \ {1} ELSE Recorded(stage)
Admit == \A r \in D :
    LET y == Add(b,stage) IN
      /\ Inside(y[r],H[r]) /\ Inside(y[r],R[r])
      /\ (Fault="last" \/ r#1 \/ Extra(y))
Collect ==
  /\ pc<=2
  /\ LET l == Legs[pc]
         cur == IF Fault="sequential" THEN Add(b,stage) ELSE b
         abort == Bad(l) \/ (pc=2 /\ remote /\ PureAlias /\ Fault#"skipAlias") \/ (Fault="perLeg" /\ pc=1 /\ kind="refund" /\ ~Inside(Add(cur,Step(l,cur))[1],H[1]))
     IN /\ pc'=IF abort THEN 4 ELSE pc+1
        /\ outcome'=IF abort THEN "abort" ELSE outcome
        /\ stage'=IF abort THEN Zero ELSE Add(stage,Step(l,cur))
        /\ b'=CASE Fault="prefix" /\ abort -> Add(b,stage)
                  [] Fault="assign" -> [b EXCEPT ![1]=0]
                  [] OTHER -> b
  /\ UNCHANGED <<kind,n,remote>>
Settle ==
  /\ pc=3 /\ pc'=4
  /\ outcome'=IF Admit THEN (IF remote /\ D={} THEN "local" ELSE "ok") ELSE "reject"
  /\ b'=IF ~Admit THEN b ELSE IF Fault="torn" THEN [b EXCEPT ![First[1]]=@+stage[First[1]]]
         ELSE IF Fault="wrap" THEN [Add(b,stage) EXCEPT ![2]=IF @>3 THEN @-8 ELSE @]
         ELSE Add(b,stage)
  /\ UNCHANGED <<kind,n,remote,stage>>
Next == Collect \/ Settle \/ (pc=4 /\ UNCHANGED vars)
Frame == outcome#"ok" => b=Start
Groups == Total(b)=Total(Start) /\ b[4]+b[5]=Start[4]+Start[5]
Sources == Potential \subseteq Declared
Bounds == outcome="ok" =>
  /\ Support(stage) \subseteq D
  /\ \A r \in Recorded(stage) : Good(b,r)
  /\ \A r \in A : stage[r]<0 => r \in Declared
\* Independent oracle over the full list and original snapshot.
Net == IF Bad(First) \/ Bad(Second) \/ kind \in {"aliasOnly","aliasZero"} THEN outcome="abort" ELSE
   LET d == Add(Step(First,Start),Step(Second,Start))
       y == Add(Start,d)
   IN IF \A r \in Recorded(d) : Good(y,r)
      THEN b=y /\ outcome=(IF remote /\ Support(d)={} THEN "local" ELSE "ok")
      ELSE b=Start /\ outcome="reject"
Semantics == pc=4 => Net
SubmittedAll == outcome="ok" => \A r \in Declared : Good(b,r)
AllDeclared == outcome \in {"ok","local"} => \A r \in Declared : Good(b,r)
=======================================================================
