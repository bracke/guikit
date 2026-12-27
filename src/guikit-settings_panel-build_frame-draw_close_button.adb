separate (Guikit.Settings_Panel.Build_Frame)
--  Close button (top-right), matching the common panel-close geometry and,
--  drawn by the one Draw_Close_Button.
procedure Draw_Close_Button is
   --  Drawn exactly where, and only when, a click hits it.
   Button : constant Guikit.Layout.Close_Button_Layout :=
     Guikit.Layout.Panel_Close_Button (Region_X, Region_Y, Region_Width, Region_Height, LH);
   Bx     : constant Natural := Button.X;
   By     : constant Natural := Button.Y;
   Btn    : constant Natural := Button.Width;
begin
   if not Button.Visible or else P.Config.Bare then
      return;
   end if;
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
end Draw_Close_Button;
