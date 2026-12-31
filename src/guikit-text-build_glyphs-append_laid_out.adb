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

   --  The joined script the cluster at Position is of: its first code point's.
   function Script_At (Position : Positive) return Joined_Scripts.Script is
     (if Laid.Clusters (Position).Glyph_Count = 0 then Joined_Scripts.Not_Joined
      else Joined_Scripts.Script_Of (Laid.Glyphs (Laid.Clusters (Position).Glyph_First)));

   --  The last cluster of the word drawn last.
   Word_Last : Natural := 0;

   --  Draw the word of a joined script whose first cluster is at Position, as
   --  far as there is room for its clusters.
   procedure Draw_Word (Position : Positive) is
      Word  : Unbounded_String;
      Units : Natural := 0;
      Last  : Natural := Position - 1;
   begin
      Word_Last := Position;
      for Next in Position .. Laid.Clusters.Last_Index loop
         exit when Script_At (Next) /= Script_At (Position);
         Word_Last := Next;
         if Last = Next - 1
           and then Cell_X + Float (Sat_Mul (Units + Laid.Clusters (Next).Units, R.Cell_Width)) <= Limit_X
         then
            Last := Next;
            Units := Units + Laid.Clusters (Next).Units;
            for G in 1 .. Laid.Clusters (Next).Glyph_Count loop
               Append (Word, Guikit.Utf8.Encode (Laid.Glyphs (Laid.Clusters (Next).Glyph_First + G - 1)));
            end loop;
         end if;
      end loop;
      Emit_Word (Glyphs, Overlay, Text, To_String (Word), Units, Cell_X, Cell_Y);
      Cell_X := (if Last = Word_Last then Cell_X + Float (Sat_Mul (Units, R.Cell_Width)) else Limit_X);
   end Draw_Word;

   --  Whether the cluster at Position is of a right-to-left run of Arabic
   --  letters or of a script that joins as they do (Syriac, N'Ko, Mandaic,
   --  Adlam and the other joined scripts written so).
   function Is_Arabic (Position : Positive) return Boolean is
     (Laid.Clusters (Position).Right_To_Left and then Laid.Clusters (Position).Glyph_Count > 0
      and then (Joined_Scripts.Is_Right_To_Left (Script_At (Position))
                or else Laid.Glyphs (Laid.Clusters (Position).Glyph_First) in
        16#0600# .. 16#077F# | 16#07C0# .. 16#07FF# | 16#0840# .. 16#08FF# | 16#FB50# .. 16#FDFF#
        | 16#FE70# .. 16#FEFC#));

   --  Whether the cluster at Position is a letter Guikit.Bidi found no
   --  presentation form for, and so left as it stands alone: most of what is
   --  written beyond Arabic and Persian.
   function Is_Unjoined (Position : Positive) return Boolean is
     (Script_At (Position) /= Joined_Scripts.Not_Joined
      or else Laid.Glyphs (Laid.Clusters (Position).Glyph_First) in
        16#0620# .. 16#063F# | 16#0641# .. 16#064A# | 16#066E# .. 16#06D5# | 16#06EE# .. 16#06EF#
        | 16#06FA# .. 16#06FF# | 16#0710# .. 16#077F# | 16#07CA# .. 16#07EA# | 16#0840# .. 16#0858#
        | 16#08A0# .. 16#08C9#);

   --  Draw the Arabic word whose leftmost, and so last, cluster is at
   --  Position as its font shapes it. Only one with an unjoined letter: the
   --  presentation forms of the others stand each in the middle of its cell.
   --
   --  @return False when the word is none of these, has no room or no font
   --  shapes it, and nothing is drawn.
   function Draw_Arabic (Position : Positive) return Boolean is
      Last     : Natural := Position - 1;
      Units    : Natural := 0;
      Unjoined : Boolean := False;
   begin
      for Next in Position .. Laid.Clusters.Last_Index loop
         --  The same run goes on: its next cluster to the right ends where
         --  this one begins.
         exit when not Is_Arabic (Next)
           or else (Next > Position
                    and then Laid.Clusters (Next).First + Laid.Clusters (Next).Length
                             /= Laid.Clusters (Next - 1).First);
         Last := Next;
         Units := Units + Laid.Clusters (Next).Units;
         Unjoined := Unjoined or else Is_Unjoined (Next);
      end loop;
      if not Unjoined or else Cell_X + Float (Sat_Mul (Units, R.Cell_Width)) > Limit_X
        or else not Emit_Shaped
          (Glyphs, Text,
           Content (Content'First + Laid.Clusters (Last).First
                    .. Content'First + Laid.Clusters (Position).First + Laid.Clusters (Position).Length - 1),
           Units, Cell_X, Cell_Y, At_End => True)
      then
         return False;
      end if;
      Word_Last := Last;
      Cell_X := Cell_X + Float (Sat_Mul (Units, R.Cell_Width));
      return True;
   end Draw_Arabic;

   Item : Guikit.Bidi.Cluster;
begin
   for Position in 1 .. Laid.Clusters.Last_Index loop
      Item := Laid.Clusters (Position);
      if Position <= Word_Last then
         null;
      elsif Skip = 0 and then Script_At (Position) /= Joined_Scripts.Not_Joined
        and then not Is_Arabic (Position)
      then
         Draw_Word (Position);
      elsif Skip = 0
        and then (Position = 1 or else Position - 1 = Word_Last or else not Is_Arabic (Position - 1))
        and then Draw_Arabic (Position)
      then
         null;
      elsif Skip > 0 and then Item.Units > 0 then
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
