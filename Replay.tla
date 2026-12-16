----------------------------- MODULE Replay -----------------------------
EXTENDS Ledger
\* Single key. Structural records stand for collision-free fingerprints.
\* Empty response at phase 2 means payload mismatch. The third
\* request field represents a floor. Legacy compares fixed zero placeholders.
\* A, B, C, D start at 10, 0, 5, 5. All requests leave C and D alone.
Req == {<<"half",1,0>>, <<"zero",1,0>>, <<"zero2",1,0>>,
        <<"read",3,0>>, <<"read",4,0>>, <<"read",3,1>>}
Base == <<10,0,5,5>>
Amount(q,x) == CASE q[1]="half" -> x[1] \div 2
                  [] q[1]="read" -> x[q[2]]
                  [] OTHER -> 0
Pay(q,x) == LET n == Amount(q,x) IN <<-n,n,0,0>>
Zero == <<0,0,0,0>>
VARIABLES original, incoming, applied, saved, b, response, phase
Init == /\ original \in Req /\ incoming \in Req
        /\ b=Base /\ phase=0 /\ applied=Zero /\ saved=Base /\ response= <<>>
Match == CASE Fault="legacy" -> applied=Zero
           [] Fault="byValue" -> Pay(incoming,Base)=applied
           [] OTHER -> incoming=original
Next ==
  \/ /\ phase=0 /\ phase'=1 /\ applied'=Pay(original,b)
     /\ b'=Add(b,applied') /\ saved'=b'
     /\ UNCHANGED <<original,incoming,response>>
  \/ /\ phase=1 /\ phase'=2
     /\ response'=IF Match THEN (IF Fault="reeval" THEN Add(b,Pay(incoming,b)) ELSE saved)
                           ELSE <<>>
     /\ UNCHANGED <<original,incoming,b,saved,applied>>
  \/ /\ phase=2 /\ UNCHANGED <<original,incoming,b,saved,applied,response,phase>>
Same == phase=2 /\ original=incoming => response=saved
Drift == phase=2 /\ original#incoming => response= <<>>
Once == phase=2 => b=Add(Base,Pay(original,Base))
============================================================================
