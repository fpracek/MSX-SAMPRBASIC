OPTION TARGET ROM32
' ON INTERVAL ... ISR: handler called from the H.TIMI hook while the main program is busy
c = 0
SUB frame
  SHARED c
  c = c + 1
END SUB
ON INTERVAL 1 ISR frame
INTERVAL ON
t = TIMER
DO
  k = k + 1
LOOP UNTIL TIMER - t >= 50
INTERVAL OFF
PRINT c >= 48; c <= 52
c = 0
ON INTERVAL 5 CALL frame
INTERVAL ON
t = TIMER
DO
  k = k + 1
LOOP UNTIL TIMER - t >= 50
INTERVAL OFF
PRINT c >= 9; c <= 11
