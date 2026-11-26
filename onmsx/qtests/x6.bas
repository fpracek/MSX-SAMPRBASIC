PRINT UCASE$("hello World 1"); "|"; LCASE$("HeLLo W"); "|"
PRINT "[" + LTRIM$("   abc  ") + "]"; "[" + RTRIM$("   abc  ") + "]"; "[" + LTRIM$("    ") + "]"; "[" + RTRIM$("") + "]"
min = 3 : max = 8 : PRINT min + max
s$ = "xyz" : t$ = UCASE$(s$) : PRINT s$; t$
PRINT MAX(MIN(5, 9), SIN(64) \ 100); MIN(LEN("abc"), 10)
