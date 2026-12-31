separate (Guikit.Text.Build_Glyphs)
function Emit_Shaped
  (Glyphs   : in out Glyph_Command_Vectors.Vector;
   Text     : Text_Command;
   Word     : String;
   Units    : Natural;
   Origin_X : Float;
   Cell_Y   : Float;
   At_End   : Boolean := False)
   return Boolean
is
   Room   : constant Float := Float (Sat_Mul (Units, R.Cell_Width));
   Em     : constant Float := Float (R.Pixel_Size);
   Index  : Integer := Word'First;
   Code   : Natural := 0;
   First  : Natural := 0;
   Font   : Natural := 0;
   Tried  : Integer := -1;
   Shaped : Guikit.Complex_Text.Word;

   procedure Try_Font (Candidate : Natural) is
      Path : constant String := Textrender.Font_Path (R.Backend, Candidate);
   begin
      Font := Candidate;
      Tried := Candidate;
      if Path /= "" then
         Shaped := Guikit.Complex_Text.Shaped (R.Words, Candidate, Path, Word);
      end if;
   end Try_Font;
begin
   --  The word needs one font for all of it: that of its first letter, or of
   --  a later one the first's font lacks.
   while Index <= Word'Last and then not Shaped.Valid loop
      Guikit.Utf8.Decode_Next_Codepoint (Word, Index, Code);
      if First = 0 then
         First := Code;
      end if;
      Seek_Rare_Font (Code);
      if Font_Has (Code) then
         declare
            Candidate : constant Natural := Textrender.Font_Index_For (R.Backend, Textrender.Codepoint (Code));
         begin
            if Candidate > Tried then
               Try_Font (Candidate);
            end if;
         end;
      end if;
   end loop;
   --  Droid Sans Fallback has the old Korean letters but not how they join;
   --  Noto Sans CJK, the next in Guikit.Fonts' chain, has both.
   if not Shaped.Valid and then First in 16#1100# .. 16#115F# and then Tried >= 0 then
      Try_Font (Tried + 1);
   end if;
   if not Shaped.Valid then
      return False;
   end if;

   Attached := (others => <>);
   declare
      Squeeze : constant Float :=
        (if Shaped.Width * Em > Room and then Shaped.Width > 0.0 then Room / (Shaped.Width * Em) else 1.0);
      Start_X : constant Float :=
        Origin_X + (if At_End then Float'Max (0.0, Room - Shaped.Width * Em) else 0.0);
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
                (R.Backend, Metrics, Start_X + Item.X * Em * Squeeze, Cell_Y - Item.Y * Em);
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
   return True;
end Emit_Shaped;
