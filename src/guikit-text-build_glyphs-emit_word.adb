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
   Room   : constant Float := Float (Sat_Mul (Units, R.Cell_Width));
   Em     : constant Float := Float (R.Pixel_Size);
   Index  : Integer := Word'First;
   First  : Natural := 0;
   Font   : Natural;
   Shaped : Guikit.Complex_Text.Word;

   --  Where no font shapes the word.
   procedure Emit_Letters is
      At_Byte : Integer := Word'First;
      State   : Guikit.Utf8.Measure_State;
      Cell_X  : Float := Origin_X;
      Base_X  : Float := Origin_X;
      Code    : Natural;
      Cells   : Natural;
      Starts  : Boolean;
   begin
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
   end Emit_Letters;
begin
   if Word = "" then
      return;
   end if;
   Guikit.Utf8.Decode_Next_Codepoint (Word, Index, First);
   Font := Textrender.Font_Index_For (R.Backend, Textrender.Codepoint (First));
   if Font_Has (First) then
      Shaped := Guikit.Complex_Text.Shaped (R.Words, Font, Textrender.Font_Path (R.Backend, Font), Word);
   end if;
   if not Shaped.Valid then
      Emit_Letters;
      return;
   end if;

   Attached := (others => <>);
   declare
      Squeeze : constant Float :=
        (if Shaped.Width * Em > Room and then Shaped.Width > 0.0 then Room / (Shaped.Width * Em) else 1.0);
      Metrics : Textrender.Glyph_Metric;
      Place   : Textrender.Glyph_Placement;
      Drawn   : Textrender.Status_Code;
   begin
      for Item of Shaped.Glyphs loop
         Drawn :=
           Textrender.Get_Glyph_By_Index
             (R.Backend, Item.Glyph, Metrics, Font,
              Style => (if Text.Italic then Textrender.Italic else Textrender.Regular));
         Note_Atlas_Generation;
         if Drawn /= Textrender.Success then
            Result.Missing_Glyph_Count := Sat_Add (Result.Missing_Glyph_Count, 1);
         elsif Metrics.W > 0 and then Metrics.H > 0 then
            Place :=
              Textrender.Place_Glyph_In_Cell
                (R.Backend, Metrics, Origin_X + Item.X * Em * Squeeze, Cell_Y - Item.Y * Em);
            Glyphs.Append
              (Glyph_Command'
                 (X         => Pixel_Snapped (Place.X),
                  Y         => Pixel_Snapped (Place.Y),
                  Width     => Float (Metrics.W),
                  Height    => Float (Metrics.H),
                  U0        => Metrics.U0,
                  V0        => Metrics.V0,
                  U1        => Metrics.U1,
                  V1        => Metrics.V1,
                  Color     => Text.Color,
                  Codepoint => First,
                  Atlas_X   => Metrics.X,
                  Atlas_Y   => Metrics.Y,
                  Atlas_W   => Metrics.W,
                  Atlas_H   => Metrics.H));
         end if;
      end loop;
   end;
end Emit_Word;
