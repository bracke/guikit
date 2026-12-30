with Guikit.Draw;

package Guikit.Browser_Controls is
   --  Shared toolbar geometry, scalar-safe text navigation and slider coordinates.
   --  Positions are logical pixels and text offsets are UTF-8 byte boundaries.

   --  Draw the five-point path star used in Files.
   --  @param Triangles Target frame geometry.
   --  @param X Horizontal centre of the icon.
   --  @param Y Vertical centre of the icon.
   --  @param Filled Use gold fill for a pinned location.
   procedure Star (Triangles : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
                   X, Y : Float; Filled : Boolean);

   --  Reserve filter space while leaving the path editor usable.
   --  @param Width Logical toolbar width.
   --  @param Editing Keep the field available on a narrow toolbar.
   --  @return Reserved filter width including padding.
   function Filter_Width (Width : Positive; Editing : Boolean) return Natural;

   --  Map a horizontal pointer position to a slider value.
   --  @param X Pointer in logical pixels.
   --  @param Left Track origin.
   --  @param Width Track span, including both endpoints.
   --  @return Clamped proportion from zero to one.
   function Fraction (X, Left : Integer; Width : Positive) return Long_Float;

   --  Move one Unicode scalar without splitting a multibyte character.
   --  @param Value Valid UTF-8 bytes.
   --  @param Offset Number of bytes before the caret.
   --  @param Forward Move right when true, left otherwise.
   --  @return Next byte boundary, clamped to the field.
   function Step (Value : String; Offset : Natural; Forward : Boolean) return Natural;

   --  Fit the text and caret to the available display width.
   --  @param Value Field contents.
   --  @param Offset Byte position of the caret.
   --  @param Units Available display units including the caret.
   --  @return Visible slice around the caret.
   function Viewport (Value : String; Offset, Units : Natural) return String;
end Guikit.Browser_Controls;
