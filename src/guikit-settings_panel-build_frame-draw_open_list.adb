separate (Guikit.Settings_Panel.Build_Frame)
--  The open list of a Dropdown, over everything else in the panel. A field
--  whose row is out of view (the panel was made smaller) has its list closed.
procedure Draw_Open_List is
begin
   if P.Listed = 0 then
      return;
   elsif not List_Shown then
      Close_List (P);
      return;
   end if;
   declare
      F : constant Field := P.Fields.Element (P.Listed);
   begin
      Guikit.Dropdown.Draw_List
        (List          => P.List,
         Labels        => F.Option_Labels,
         Current       => Option_Index (F),
         Rectangles    => Rectangles,
         Text          => Text,
         Accessibility => Accessibility,
         Name          => F.Label,
         Box_X         => P.Box_X,
         Box_Y         => P.Box_Y,
         Box_Width     => P.Box_W,
         Box_Height    => P.Box_H,
         Region_X      => Region_X,
         Region_Y      => Region_Y,
         Region_Width  => Region_Width,
         Region_Height => Region_Height,
         Line_Height   => LH,
         Hover_X       => Hover_X,
         Hover_Y       => Hover_Y);
      if not Guikit.Dropdown.Is_Open (P.List) then
         P.Listed := 0;
      end if;
   end;
end Draw_Open_List;
