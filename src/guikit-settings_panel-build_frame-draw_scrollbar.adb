separate (Guikit.Settings_Panel.Build_Frame)
--  Scrollbar.
procedure Draw_Scrollbar is
   Max_Scroll : constant Natural := (if Vis_N > P.Visible_Rows then Vis_N - P.Visible_Rows else 0);
   Thumb : constant Guikit.Layout.Scrollbar_Thumb :=
     Guikit.Layout.Calculate_Scrollbar_Thumb
       (Track_Length    => G.Avail_H,
        Visible_Amount  => P.Visible_Rows,
        Total_Amount    => Vis_N,
        Scroll_Position => P.Offset,
        Max_Scroll      => Max_Scroll,
        Min_Length      => Guikit.Layout.Scrollbar_Min_Thumb (LH));
begin
   if Thumb.Length > 0 and then G.Avail_H > 0 then
      Guikit.Widgets.Draw_Scrollbar
        (Rectangles   => Rectangles,
         Clip_Width   => Clip_Width,
         Clip_Height  => Clip_Height,
         Track_X      => Region_X + Region_Width - Bar_W,
         Track_Y      => G.Rows_Top,
         Track_Length => G.Avail_H,
         Thumb        => Thumb,
         Line_Height  => LH);
      Guikit.Scroll_Bars.Place
        (P.Bar, Region_X + Region_Width - Bar_W, G.Rows_Top, Bar_W, G.Avail_H, Thumb,
         Page => P.Visible_Rows, Furthest => Max_Scroll);
   else
      Guikit.Scroll_Bars.Remove (P.Bar);
   end if;
end Draw_Scrollbar;
