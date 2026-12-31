private package Guikit.Marks is

   --  Which codepoints are marks: accents, points, vowel signs and tone marks that
   --  stand on the letter before them and take no room of their own.

   --  Whether Unicode says a codepoint is a nonspacing or enclosing mark (Mn
   --  or Me). Mongolian's are left out: they say how a letter is written.
   --
   --  @param Codepoint A Unicode codepoint.
   --  @return True for a mark.
   function Is_Mark (Codepoint : Natural) return Boolean;

end Guikit.Marks;
