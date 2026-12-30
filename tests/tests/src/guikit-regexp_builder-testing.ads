package Guikit.Regexp_Builder.Testing is
   --  What the suite reaches of Guikit.Regexp_Builder that is not part of its
   --  interface.

   --  The expression a pattern's blocks write.
   --
   --  @param Item The blocks.
   --  @return The expression that stands for them.
   function Expression_Of (Item : Pattern) return String;

   --  Read an expression as blocks.
   --
   --  @param Expression The expression.
   --  @param Item The blocks Expression_Of writes it from.
   --  @return False when no blocks write exactly this expression.
   function Read (Expression : String; Item : out Pattern) return Boolean;

end Guikit.Regexp_Builder.Testing;
