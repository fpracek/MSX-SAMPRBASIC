' STRING$, SPACE$, HEX$, INSTR
PRINT STRING$(5, 42); "|"; STRING$(3, "ab"); "|"; SPACE$(4); "|"
PRINT HEX$(255); " "; HEX$(0); " "; HEX$(4096); " "; HEX$(-1); " "; HEX$(&H1A2)
s$ = "hello world"
PRINT INSTR(s$, "o"); INSTR(s$, "wor"); INSTR(s$, "xyz"); INSTR(6, s$, "o"); INSTR(s$, "")
PRINT INSTR(9, s$, "o"); INSTR(s$, "hello world!"); INSTR("", "a"); INSTR(1, s$, "d")
PRINT LEN(STRING$(300, 65)); LEN(SPACE$(0)); LEN(STRING$(-1, 65))
t$ = STRING$(3, "-") + HEX$(171) + SPACE$(2) + "x"
PRINT t$; LEN(t$)
