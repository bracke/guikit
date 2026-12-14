separate (Guikit.Command_Palette.Build_Frame)
procedure Draw_Result_Rows is
   Enabled : Guikit.Layout.Palette_Enabled_Vectors.Vector;
begin
   for C of P.Ranked loop
      Enabled.Append (C.Enabled);
   end loop;
   declare
      Row_List : constant Guikit.Layout.Palette_Result_Row_Vectors.Vector :=
        Guikit.Layout.Calculate_Palette_Result_Rows (Layout, Enabled, P.Selected, P.Offset);
   begin
      --  The rows' list, over the whole results area so every row nests in
      --  it (A11y.Hosts.Nested), and before them: a screen reader reads the
      --  rows as its items, not as loose children of the dialog.
      if not Row_List.Is_Empty then
         Accessibility.Append
           (Guikit.Draw.Accessibility_Node'
              (Role => Guikit.Draw.Role_List, X => Layout.Results_X, Y => Layout.Results_Y,
               Width => Layout.Results_Width, Height => Layout.Results_Height,
               Name => (if Length (P.Results_Name) > 0 then P.Results_Name else P.Config.Title),
               others => <>));
      end if;
      for Row of Row_List loop
         Draw_Result_Row (Row);
      end loop;
   end;
end Draw_Result_Rows;
