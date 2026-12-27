separate (Guikit.Command_Palette.Build_Frame)
procedure Draw_Close_Button is
begin
   if P.Config.Overlay then
      declare
         Button : constant Guikit.Layout.Close_Button_Layout :=
           Guikit.Layout.Panel_Close_Button (Layout.X, Layout.Y, Layout.Width, Layout.Height, LH);
         Bx     : constant Natural := Button.X;
         By     : constant Natural := Button.Y;
         Btn    : constant Natural := Button.Width;
      begin
         if Button.Visible then
            Guikit.Widgets.Draw_Close_Button
              (Rectangles => Rectangles, Text => Text, Clip_Width => Clip_Width, Clip_Height => Clip_Height,
               Button_X => Bx, Button_Y => By, Button_Width => Btn, Button_Height => Btn,
               Line_Height => LH,
               Hovered =>
                 Hover_X >= Bx and then Hover_X < Bx + Btn and then Hover_Y >= By and then Hover_Y < By + Btn);
            Accessibility.Append
              (Guikit.Draw.Accessibility_Node'
                 (Role => Guikit.Draw.Role_Button, X => Bx, Y => By,
                  Width => Btn, Height => Btn, Name => P.Config.Close_Label, others => <>));
         end if;
      end;
   end if;
end Draw_Close_Button;
