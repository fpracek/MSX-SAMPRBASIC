' DIM x(n) AS BYTE
DIM a(9) AS BYTE, w(4)
FOR i = 0 TO 9 : a(i) = i * 30 : NEXT i
PRINT a(0); a(1); a(8); a(9)
a(3) = 300 : PRINT a(3)
a(0) = -1 : PRINT a(0)
w(2) = a(8) + 1 : PRINT w(2)
a(2) = 99 : a(1) = w(2)
PRINT a(1); a(2)
w(0) = 1000 : a(4) = w(0) : PRINT a(4)
PRINT UBOUND(a); UBOUND(w)
p = VARPTR(a(0)) : PRINT PEEK(p + 8)
POKE p + 5, 77 : PRINT a(5)
a(6) = w(0) + a(8) : PRINT a(6)
READ a(7), a(8) : PRINT a(7); a(8)
DATA 12, 300
s = 0 : FOR i = 0 TO 9 : s = s + a(i) : NEXT i : PRINT s
