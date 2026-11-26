n = 0
SUB f1
  SHARED n
  n = n + 1
END SUB
ON KEY(1) CALL f1
t = TIMER
DO
  k = k + 1
LOOP UNTIL TIMER - t >= 3000
PRINT "f1 presses"; n
