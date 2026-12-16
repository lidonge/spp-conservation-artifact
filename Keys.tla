------------------------------ MODULE Keys ------------------------------
EXTENDS Ledger
\* One matching keyed request with ring evidence, asynchronous log and
\* later retry. settled is a ghost counter. Losing both volatile copies
\* before flush is deliberately outside Core-Q.
VARIABLES b, settled, ring, disk, valid, answer
vars == <<b,settled,ring,disk,valid,answer>>
Init == /\ b= <<2,0,0>> /\ settled=0 /\ ring=FALSE /\ disk=FALSE /\ valid=TRUE /\ answer="none"
Submit ==
  /\ IF ~valid /\ (Fault#"lookupFirst" \/ ~(ring \/ disk))
     THEN /\ answer'="expired" /\ UNCHANGED <<b,settled,ring>>
     ELSE IF ring \/ disk
       THEN /\ answer'="cached" /\ UNCHANGED <<b,settled,ring>>
       ELSE /\ b[1]>0 /\ b'=Add(b,Move(1,2,1)) /\ settled'=settled+1
            /\ ring'=TRUE /\ answer'="new"
  /\ UNCHANGED <<disk,valid>>
Flush == ring /\ ~disk /\ disk'=TRUE /\ UNCHANGED <<b,settled,valid,answer,ring>>
Forget == ring /\ (disk \/ Fault="evict")
          /\ ring'=FALSE /\ UNCHANGED <<b,settled,valid,answer,disk>>
Expire == valid /\ valid'=FALSE /\ answer'="none" /\ UNCHANGED <<b,settled,ring,disk>>
Next == Submit \/ Flush \/ Forget \/ Expire \/ UNCHANGED vars
Once == settled<=1
Priority == ~valid => answer \in {"none","expired"}
Sum == Total(b)=2
=======================================================================
