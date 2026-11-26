OPTION TARGET ROM32
n = 0
SUB hit
  SHARED n
  PRINT "in hit"
  n = n + 1
END SUB
ON SPRITE CALL hit
PRINT "reg"
POKE &HF3E7, &H20
PRINT "poked"
FOR i = 1 TO 3 : NEXT i
PRINT "after"
PRINT n
