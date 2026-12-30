package body Guikit.Regexp_Builder.Testing is

   function Expression_Of (Item : Pattern) return String renames Guikit.Regexp_Builder.Expression_Of;

   function Read (Expression : String; Item : out Pattern) return Boolean renames Guikit.Regexp_Builder.Read;

end Guikit.Regexp_Builder.Testing;
