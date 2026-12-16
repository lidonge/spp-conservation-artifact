----------------------------- MODULE Wallet -----------------------------
EXTENDS Vote
\* Force the two specific executions of the wallet example. Each successful
\* transition must actually be enabled in Vote, including correction.
CONSTANT First
VARIABLE step
Begin == Init /\ step=0
Schedule ==
  CASE step=0 -> Register(1)
    [] step=1 -> Register(2)
    [] step=2 -> Stage(1,1)
    [] step=3 -> Stage(1,2)
    [] step=4 -> Stage(2,3)
    [] step=5 -> Stage(2,1)
    [] step=6 -> Stage(2,2)
    [] step=7 -> Stage(1,3)
    [] step=8 -> Decide(1)
    [] step=9 -> Decide(2)
    [] step=10 -> Correct(First,3)
    [] step=11 -> IF First=1 THEN Unwind(1,1) ELSE Correct(1,3)
    [] step=12 -> IF First=1 THEN Correct(2,3) ELSE Finish(2)
    [] step=13 -> IF First=1 THEN Finish(2) ELSE Finish(1)
    [] step=14 -> IF First=1 THEN Unwind(1,2) ELSE Exclusive(2)
    [] step=15 -> Release(1)
    [] step=16 -> Exclusive(1)
    [] step=17 -> Exclusive(2)
Last == IF First=1 THEN 18 ELSE 15

Run == \/ /\ step<Last /\ Schedule /\ step'=step+1
       \/ /\ step=Last /\ UNCHANGED <<step,vars>>
Expected ==
  /\ step=10 => phase[1]="yes" /\ phase[2]="no"
  /\ step=11 => IF First=1 THEN phase[1]="unwind" ELSE p[3][1]=100
  /\ step>=Last-1 => hist= <<1>> /\ c[1][1]=20
  /\ step=Last => phase[2]="done"
NotReached == step#Last
=======================================================================
