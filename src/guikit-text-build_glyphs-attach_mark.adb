separate (Guikit.Text.Build_Glyphs)
procedure Attach_Mark (Mark : Textrender.Codepoint; Metrics : Textrender.Glyph_Metric) is
   Font : constant Natural := Textrender.Font_Index_For (R.Backend, Mark);

   --  Mark on the glyph of On, where one font draws both and attaches them.
   procedure Find
     (On     : Integer;
      Kind   : Textrender.Mark_Attachment_Kind;
      Found  : out Boolean;
      DX, DY : out Float) is
   begin
      Found := False;
      DX := 0.0;
      DY := 0.0;
      if On /= No_Glyph and then Textrender.Font_Index_For (R.Backend, Textrender.Codepoint (On)) = Font then
         Textrender.Mark_Offset
           (R.Backend,
            Base_Index => Textrender.Glyph_Index_For (R.Backend, Textrender.Codepoint (On)),
            Mark_Index => Textrender.Glyph_Index_For (R.Backend, Mark),
            Kind       => Kind,
            Found      => Found,
            DX         => DX,
            DY         => DY,
            Font_Index => Font);
      end if;
   end Find;

   Found  : Boolean;
   DX, DY : Float;
begin
   Find (Attached.Mark, Textrender.Mark_To_Mark, Found, DX, DY);
   if Found then
      Attached.Mark_X := Attached.Mark_X + DX;
      Attached.Mark_Y := Attached.Mark_Y - DY;
   else
      Find (Attached.Base, Textrender.Mark_To_Base, Found, DX, DY);
      Attached.Mark_X :=
        (if Found then DX
         elsif Metrics.Bearing_X + Float (Metrics.W) / 2.0 < 0.0 then Attached.Advance
         else 0.0);
      Attached.Mark_Y := -DY;
   end if;
   Attached.Mark := Integer (Mark);
end Attach_Mark;
