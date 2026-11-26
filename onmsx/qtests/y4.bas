' ON STRIG(0) CALL (space bar): waits for three presses
n = 0
SUB onspace
  SHARED n
  n = n + 1
END SUB
ON STRIG(0) CALL onspace
DO
  k = k + 1
LOOP UNTIL n >= 3
PRINT "presses"; n
