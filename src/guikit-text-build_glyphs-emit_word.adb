separate (Guikit.Text.Build_Glyphs)
procedure Emit_Word
  (Glyphs   : in out Glyph_Command_Vectors.Vector;
   Overlay  : Boolean;
   Text     : Text_Command;
   Word     : String;
   Units    : Natural;
   Origin_X : Float;
   Cell_Y   : Float)
is
   At_Byte : Integer := Word'First;
   State   : Guikit.Utf8.Measure_State;
   Cell_X  : Float := Origin_X;
   Base_X  : Float := Origin_X;
   Code    : Natural;
   Cells   : Natural;
   Starts  : Boolean;
begin
   if Emit_Shaped (Glyphs, Text, Word, Units, Origin_X, Cell_Y) then
      return;
   end if;
   --  No font shapes the word.
   while At_Byte <= Word'Last loop
      Guikit.Utf8.Decode_Next_Codepoint (Word, At_Byte, Code);
      Guikit.Utf8.Measure (State, Code, Cells, Starts);
      --  A letter of two cells is no picture: one cell's rules draw it.
      Emit_Codepoint
        (Glyphs, Overlay, Text, Code, Natural'Min (Cells, 1),
         Origin_X => (if Cells = 0 then Base_X else Cell_X), Cell_Y => Cell_Y);
      if Cells > 0 then
         Base_X := Cell_X;
         Cell_X := Cell_X + Float (Sat_Mul (Cells, R.Cell_Width));
      end if;
   end loop;
end Emit_Word;
