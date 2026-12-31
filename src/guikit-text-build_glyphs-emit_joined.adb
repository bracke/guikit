separate (Guikit.Text.Build_Glyphs)
function Emit_Joined
  (Glyphs   : in out Glyph_Command_Vectors.Vector;
   Overlay  : Boolean;
   Text     : Text_Command;
   Codes    : Textrender.Codepoint_List;
   Origin_X : Float;
   Cell_Y   : Float)
   return Boolean
is
   First : constant Textrender.Codepoint := Codes (Codes'First);

   procedure Emit (Code : Textrender.Codepoint; Units : Natural; At_X : Float) is
   begin
      Emit_Codepoint
        (Glyphs, Overlay, Text, Code, Units, Origin_X => At_X, Cell_Y => Cell_Y);
   end Emit;

   --  The modern syllable of a leading consonant and a vowel, Unicode's
   --  arithmetic, with a final where there is one.
   Lead_Base  : constant := 16#1100#;
   Vowel_Base : constant := 16#1161#;
   Final_Base : constant := 16#11A7#;
   subtype Lead is Textrender.Codepoint range Lead_Base .. 16#1112#;
   subtype Vowel is Textrender.Codepoint range Vowel_Base .. 16#1175#;
   subtype Final is Textrender.Codepoint range 16#11A8# .. 16#11C2#;
   subtype Syllable is Textrender.Codepoint range 16#AC00# .. 16#D7A3#;
begin
   if Codes'Length < 2 then
      return False;

   elsif First in Lead | Syllable then
      declare
         Composed : Textrender.Codepoint := First;
         Next     : Positive := Codes'First + 1;
      begin
         if First in Lead then
            if Codes (Next) in Vowel then
               Composed :=
                 Syllable'First + ((First - Lead_Base) * 21 + (Codes (Next) - Vowel_Base)) * 28;
               Next := Next + 1;
            end if;
         end if;
         if Composed in Syllable and then Next <= Codes'Last and then Codes (Next) in Final
           and then (Composed - Syllable'First) mod 28 = 0
         then
            Composed := Composed + (Codes (Next) - Final_Base);
            Next := Next + 1;
         end if;
         --  Old letters have no composed syllable. A font that has them makes
         --  one of their forms; without it they are drawn on each other.
         if Next <= Codes'Last then
            declare
               Syllable_Text : Unbounded_String;
            begin
               for Code of Codes loop
                  Append (Syllable_Text, Guikit.Utf8.Encode (Natural (Code)));
               end loop;
               if Emit_Shaped (Glyphs, Text, To_String (Syllable_Text), 2, Origin_X, Cell_Y) then
                  return True;
               end if;
            end;
         end if;
         Emit (Composed, 2, Origin_X);
         for Index in Next .. Codes'Last loop
            Emit (Codes (Index), 0, Origin_X);
         end loop;
         return True;
      end;

   elsif Guikit.Utf8.Is_Regional_Indicator (First) then
      if not Emit_Colour_Glyph (Codes, Origin_X, Cell_Y, Overlay) then
         Emit (First, 1, Origin_X);
         Emit (Codes (Codes'First + 1), 1, Origin_X + Float (R.Cell_Width));
      end if;
      return True;

   --  A digit, # or * on a key.
   elsif First < 16#80# and then Codes (Codes'Last) = 16#20E3# then
      if not Emit_Colour_Glyph (Codes, Origin_X, Cell_Y, Overlay) then
         Emit (First, 1, Origin_X);
         Emit (16#20E3#, 0, Origin_X);
      end if;
      return True;

   --  An emoji with what asks for its picture, gives it a skin tone or joins
   --  others to it.
   elsif First >= 16#2190#
     and then (for all Code of Codes => Code in 16#200D# | 16#2190# .. 16#2BFF# | 16#FE0E# .. 16#FE0F#
                 | 16#1F000# .. 16#1FAFF# | 16#E0020# .. 16#E007F#)
   then
      if not Emit_Colour_Glyph (Codes, Origin_X, Cell_Y, Overlay) then
         Emit (First, 2, Origin_X);
      end if;
      return True;
   end if;
   return False;
end Emit_Joined;
