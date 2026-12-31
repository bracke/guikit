separate (Guikit.Text.Build_Glyphs)
procedure Append_Laid_Out
  (Glyphs  : in out Glyph_Command_Vectors.Vector;
   Overlay : Boolean;
   Text    : Text_Command;
   Content : String)
is
   Laid    : constant Guikit.Bidi.Line := Guikit.Bidi.Lay_Out (Content, Font_Has'Access);
   Cell_X  : Float := Float (Text.X);
   Cell_Y  : constant Float := Float (Text.Y);
   Limit_X : constant Float := Float (Sat_Add (Text.X, Text.Width));
   --  The cells cut off on the left: the ones the command names, or by
   --  default those a right-to-left paragraph too long for its box loses.
   Skip    : Natural :=
     (if Text.Cut_Columns = Auto_Cut then Guikit.Bidi.Cut_Columns (Laid, Text.Width / R.Cell_Width)
      else Text.Cut_Columns);

   --  The stroke that lengthens a join between Arabic letters.
   Tatweel : constant := 16#0640#;

   --  Whether a lam-alef ligature is joined to the letter before it, on its
   --  right: one of the four final forms.
   function Is_Joined_Ligature (Code : Natural) return Boolean is
     (Code in 16#FEF6# | 16#FEF8# | 16#FEFA# | 16#FEFC#);

   --  The cluster's glyphs drawn one by one: none when it is one shape.
   Glyph_Count : Natural;
begin
   for Item of Laid.Clusters loop
      if Skip > 0 and then Item.Units > 0 then
         --  Cut off: a wide cluster the cut runs through leaves its
         --  remaining cells blank.
         if Item.Units > Skip then
            Cell_X := Cell_X + Float (Sat_Mul (Item.Units - Skip, R.Cell_Width));
         end if;
         Skip := Skip - Natural'Min (Skip, Item.Units);
      elsif Skip = 0 or else Item.Units > 0 then
         exit when Item.Units > 0
           and then Cell_X + Float (Sat_Mul (Item.Units, R.Cell_Width)) > Limit_X;
         if Item.Units = 2 and then Item.Glyph_Count > 1
           and then Emit_Joined
             (Glyphs, Overlay, Text,
              [for I in 1 .. Item.Glyph_Count => Laid.Glyphs (Item.Glyph_First + I - 1)],
              Cell_X, Cell_Y)
         then
            Glyph_Count := 0;
         else
            Glyph_Count := Item.Glyph_Count;
         end if;
         for G in Item.Glyph_First .. Item.Glyph_First + Glyph_Count - 1 loop
            declare
               Base   : constant Boolean := G = Item.Glyph_First and then Item.Units > 0;
               --  A lam-alef ligature is one glyph over two letters' cells.
               --  Joined to the letter on its right it stands in the left
               --  one, the stroke of the join drawn on through the other;
               --  alone it stands in the middle of both.
               Joined : constant Boolean :=
                 Base and then Item.Ligature and then Item.Units = 2
                 and then Is_Joined_Ligature (Laid.Glyphs (G)) and then Font_Has (Tatweel);
            begin
               if Joined then
                  Emit_Codepoint
                    (Glyphs, Overlay, Text, Tatweel,
                     Unit_Width => 1,
                     Origin_X   => Cell_X + Float (R.Cell_Width),
                     Cell_Y     => Cell_Y);
               end if;
               Emit_Codepoint
                 (Glyphs,
                  Overlay,
                  Text,
                  Laid.Glyphs (G),
                  Unit_Width => (if Base then Item.Units else 0),
                  Origin_X   =>
                    (if Base and then Item.Ligature and then not Joined
                     then Cell_X + Float (Sat_Mul (Item.Units - 1, R.Cell_Width)) / 2.0
                     else Cell_X),
                  Cell_Y     => Cell_Y);
            end;
         end loop;
         Cell_X := Cell_X + Float (Sat_Mul (Item.Units, R.Cell_Width));
      end if;
   end loop;
end Append_Laid_Out;
