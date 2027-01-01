separate (Guikit.Command_Palette.Build_Frame)
procedure Draw_Search_Field is
   From, To : Natural;
begin
   P.Drawn :=
     (X => Field_X, Y => Layout.Search_Y, Width => Field_W, Height => Layout.Search_Height,
      Line_Height => LH, Scrolled => Field);
   Guikit.Widgets.Draw_Input_Field
     (Rectangles, Clip_Width, Clip_Height, Layout.Search_X, Layout.Search_Y,
      Search_W, Layout.Search_Height);
   if Focused then
      Guikit.Text_Fields.Selected_Range (P.Field, From, To);
      Guikit.Widgets.Draw_Field_Selection
        (Rectangles, Clip_Width, Clip_Height, Field_X, Text_Y, Field_W, LH,
         Q, From, To, Field.Skip_Bytes, LH, Has_Glyph);
   end if;
   if Q'Length > 0 then
      --  Clipped to the field: the text command's width bounds the glyphs.
      Text.Append
        (Guikit.Draw.Text_Command'
           (X => Field_X, Y => Text_Y, Width => Field_W, Height => LH,
            Text => To_Unbounded_String (Shown_Query),
            --  Red when nothing matches, as in a toolbar's search field.
            Color => (if Count = 0 then Guikit.Draw.Error_Text_Color else Guikit.Draw.Text_Color),
            Cut_Columns => Field.Cut_Columns, others => <>));
   elsif Length (P.Config.Placeholder) > 0 then
      Text.Append
        (Guikit.Draw.Text_Command'
           --  Past the caret, which stands at the field's start while it is
           --  empty: the caret is not drawn over the first letter.
           (X => Field_X + (if Focused then 2 * Caret_W else 0), Y => Text_Y,
            Width => Field_W - (if Focused and then Field_W > 2 * Caret_W then 2 * Caret_W else 0), Height => LH,
            Text => P.Config.Placeholder, Color => Guikit.Draw.Muted_Text_Color, others => <>));
   end if;
   if Focused then
      Guikit.Widgets.Draw_Focus_Ring
        (Rectangles, Clip_Width, Clip_Height, Layout.Search_X, Layout.Search_Y,
         Search_W, Layout.Search_Height);
      Guikit.Widgets.Draw_Caret
        (Rectangles, Clip_Width, Clip_Height, Caret_X, Text_Y, LH, LH);
   end if;
   Accessibility.Append
     (Guikit.Draw.Accessibility_Node'
        (Role => Guikit.Draw.Role_Text_Input, X => Layout.Search_X, Y => Layout.Search_Y,
         Width => Search_W, Height => Layout.Search_Height,
         Name => To_Unbounded_String (Q), Focused => Focused, others => <>));
end Draw_Search_Field;
