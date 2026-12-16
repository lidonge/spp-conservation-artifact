----------------------------- MODULE Copies -----------------------------
EXTENDS Ledger
CONSTANT Mode
\* Prefix length abstracts a proven copy of zero, one or two whole
\* primary rounds. No splits, branching/forks or corrupt media modeled.
S == 1..3
VARIABLES image, live, ack, flushed, oldFence, serving
vars == <<image,live,ack,flushed,oldFence,serving>>
Init == /\ image= <<0,0,0>> /\ live=S /\ ack=0 /\ flushed= <<0,0>>
        /\ oldFence=FALSE /\ serving=1
Produce ==
  /\ serving=1 /\ ~oldFence /\ image[1]=ack /\ ack<2
  /\ image'=[image EXCEPT ![1]=@+1]
  /\ UNCHANGED <<live,ack,flushed,oldFence,serving>>
Catch(s) ==
  /\ s \in live /\ serving=1 /\ s#1 /\ image[s]<image[1]
  /\ image'=[image EXCEPT ![s]=image[1]]
  /\ UNCHANGED <<live,ack,flushed,oldFence,serving>>
Flush(s) ==
  /\ Mode="disk" /\ s \in 1..2 /\ s \in live /\ flushed[s]<image[s]
  /\ flushed'=[flushed EXCEPT ![s]=image[s]]
  /\ UNCHANGED <<live,image,ack,oldFence,serving>>
Reply ==
  /\ serving=1 /\ ack<image[1]
  /\ CASE Mode="primary" -> Fault="solo" \/ \E s \in live \ {1} : image[s]=image[1]
       [] Mode="vote" -> \A s \in S : s \in live /\ image[s]=image[1]
       [] OTHER -> flushed[1]=image[1] /\ (Fault="one" \/ flushed[2]=image[1])
  /\ ack'=image[1] /\ UNCHANGED <<live,image,flushed,oldFence,serving>>
Fail(s) ==
  /\ Mode#"disk" /\ s \in live /\ Cardinality(live)>1
  /\ Mode="vote" \/ Fault="two" \/ (s=1 /\ live=S)
  /\ live'=live \ {s} /\ image'=[image EXCEPT ![s]=0]
  /\ serving'=IF serving=s THEN 0 ELSE serving
  /\ UNCHANGED <<ack,flushed,oldFence>>
Takeover ==
  /\ serving=0 /\ Mode="primary" /\ ~oldFence
  /\ LET best == CHOOSE s \in live : \A t \in live : image[s]>=image[t]
     IN /\ serving'=2
        /\ image'=[image EXCEPT ![2]=IF Fault="stale" THEN @ ELSE image[best]]
  /\ oldFence'=TRUE /\ UNCHANGED <<ack,flushed,live>>
PowerLoss ==
  /\ Mode="disk" /\ serving=1
  /\ image'= <<flushed[1],flushed[2],0>> /\ serving'=0
  /\ UNCHANGED <<ack,flushed,live,oldFence>>
\* Cold return of an empty process is not a restoration of its prefix.
Cold(s) ==
  /\ Fault="cold" /\ s \notin live /\ live'=live \cup {s}
  /\ UNCHANGED <<image,ack,flushed,serving,oldFence>>
Next == Produce \/ Reply \/ Takeover \/ PowerLoss \/ UNCHANGED vars
        \/ \E s \in S : Catch(s) \/ Flush(s) \/ Fail(s) \/ Cold(s)
Survives == \E s \in live : image[s]>=ack
Ready == serving#0 => image[serving]>=ack
Both == Mode="disk" /\ serving=0 => image[1]>=ack /\ image[2]>=ack
=======================================================================
