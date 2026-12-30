with Guikit.Text_Fields;

separate (Guikit.Settings_Panel.Build_Frame)
--  The value control of one field row -- toggle, segmented choice, dropdown,
--  number stepper, text or shortcut box, or button row -- and its hit rects. I is
--  the field's index, F the field, Row_Y the top of its row.
procedure Draw_Control (I : Positive; F : Field; Row_Y : Natural) is
begin
   case F.Kind is
      when Toggle =>
         declare
            TW : constant Natural := Natural'Min (G.Ctrl_W, 2 * LH);
            TH : constant Natural := Ctrl_H;
            TX : constant Natural := G.Ctrl_X + G.Ctrl_W - TW;
            TY : constant Natural := Row_Y + (Row_H - TH) / 2;
         begin
            Guikit.Widgets.Draw_Toggle
              (Rectangles, Clip_Width, Clip_Height, TX, TY, TW, TH, Is_True (F.Value));
            Add_Hit (Hit_Toggle, I, 0, TX, TY, TW, TH);
            Accessibility.Append
              (Guikit.Draw.Accessibility_Node'
                 (Role => Guikit.Draw.Role_Check_Box, X => TX, Y => TY, Width => TW, Height => TH,
                  Name => F.Label, Description => F.Help, Enabled => F.Enabled, Selected => Is_True (F.Value),
                  Focused => F.Enabled and then Focused and then I = P.Focused));
         end;

      when Choice =>
         declare
            Count : constant Natural := Natural (F.Option_Labels.Length);
         begin
            if Count > 0 and then G.Ctrl_W > 0 then
               declare
                  --  Fill the field row (leaving a small margin) so
                  --  the choice buttons are comfortably tall.
                  SH    : constant Natural := Ctrl_H;
                  SY    : constant Natural := Row_Y + (Row_H - SH) / 2;
                  Segs  : Guikit.Segmented.Segment_Vectors.Vector;
                  Tips  : Guikit.Draw.Tooltip_Command_Vectors.Vector;
                  Base : constant Natural := Accessibility.Last_Index;
                  Active : constant Natural := Option_Index (F);

                  --  A choice whose options do not fit the shared value
                  --  column grows to the left, as far as its own label's
                  --  text leaves room, instead of squeezing its options
                  --  into clipped fragments ("Dateity", "Größ").
                  Need       : constant Natural := Control_Width (F);
                  Label_Need : constant Natural :=
                    Guikit.Layout.Label_Pixel_Width (To_String (F.Label), Cell_W) + Pad;
                  Room       : constant Natural :=
                    (if Content_W > Label_Need then Content_W - Label_Need else 0);
                  Row_W      : constant Natural :=
                    (if Need > G.Ctrl_W then Natural'Min (Need, Natural'Max (G.Ctrl_W, Room))
                     else G.Ctrl_W);
                  Row_X      : constant Natural := Content_X + Content_W - Row_W;
               begin
                  for J in 1 .. Count loop
                     Segs.Append
                       (Guikit.Segmented.Segment'
                          (Label => F.Option_Labels.Element (J), Enabled => F.Enabled, others => <>));
                  end loop;
                  Guikit.Segmented.Build_Frame
                    (Segments => Segs, Active => Active,
                     Region_X => Row_X, Region_Y => SY, Region_Width => Row_W,
                     Region_Height => SH, Clip_Width => Clip_Width, Clip_Height => Clip_Height,
                     Line_Height => LH, Hover_X => Hover_X, Hover_Y => Hover_Y,
                     Rectangles => Rectangles, Text => Text, Tooltips => Tips, Accessibility => Accessibility);
                  for J in 1 .. Count loop
                     declare
                        Cell : Guikit.Draw.Accessibility_Node renames Accessibility (Base + J);
                     begin
                        Cell.Description := F.Label;
                        Cell.Focused := F.Enabled and then Focused and then I = P.Focused
                          and then J = Natural'Max (1, Active);
                        Add_Hit (Hit_Choice, I, J, Cell.X, SY, Cell.Width, SH);
                     end;
                  end loop;
               end;
            end if;
         end;

      when Dropdown =>
         declare
            BY    : constant Natural := Row_Y + (Row_H - Ctrl_H) / 2;
            Open  : constant Boolean := I = P.Listed;
            Shown : constant UString := Shown_Option (F);
         begin
            Guikit.Dropdown.Draw_Box
              (Rectangles, Text, Clip_Width, Clip_Height, G.Ctrl_X, BY, G.Ctrl_W, Ctrl_H, LH, Shown, Open, F.Enabled);
            Add_Hit (Hit_Dropdown, I, 0, G.Ctrl_X, BY, G.Ctrl_W, Ctrl_H);
            if Open then
               P.Box_X := G.Ctrl_X;
               P.Box_Y := BY;
               P.Box_W := G.Ctrl_W;
               P.Box_H := Ctrl_H;
               List_Shown := True;
            end if;
            --  The box alone: a screen reader's press lands on it and opens
            --  the list, where the keyboard then is.
            Accessibility.Append
              (Guikit.Draw.Accessibility_Node'
                 (Role => Guikit.Draw.Role_Combo_Box, X => G.Ctrl_X, Y => BY, Width => G.Ctrl_W, Height => Ctrl_H,
                  Name => F.Label, Description => Shown, Enabled => F.Enabled,
                  Focused => F.Enabled and then Focused and then I = P.Focused and then not Open, Selected => Open));
         end;

      when Number =>
         declare
            Btn : constant Natural := LH;
            BH  : constant Natural := Ctrl_H;
            BY  : constant Natural := Row_Y + (Row_H - BH) / 2;
            Val_X : constant Natural := G.Ctrl_X + Btn;
            Val_W : constant Natural := (if G.Ctrl_W > 2 * Btn then G.Ctrl_W - 2 * Btn else 0);
            Up_X  : constant Natural := G.Ctrl_X + G.Ctrl_W - Btn;
         begin
            Guikit.Widgets.Draw_Number_Stepper
              (Rectangles, Text, Clip_Width, Clip_Height, BY, BH, BY + (BH - LH) / 2, LH,
               Val_X, Val_W, F.Value, G.Ctrl_X, Up_X, Btn,
               To_Unbounded_String ("-"), To_Unbounded_String ("+"));
            Add_Hit (Hit_Step_Down, I, 0, G.Ctrl_X, BY, Btn, BH);
            Add_Hit (Hit_Step_Up, I, 0, Up_X, BY, Btn, BH);
         end;

      when Settings_Panel.Text =>
         declare
            TH      : constant Natural := Ctrl_H;
            TY      : constant Natural := Row_Y + (Row_H - TH) / 2;
            VY      : constant Natural := Row_Y + (Row_H - LH) / 2;
            Text_W  : constant Natural := (if G.Ctrl_W > 2 * Field_Inset then G.Ctrl_W - 2 * Field_Inset else 0);
            Caret_W : constant Natural := Guikit.Layout.Caret_Width (LH);
            Editing : constant Boolean := F.Enabled and then Focused and then I = P.Focused;
            Value   : constant String := To_String (F.Value);
            --  The caret stands where the caller put it (Set_Focused_Caret),
            --  at the end until then; a long value scrolls so it stays in the
            --  field (Guikit.Text_Fields).
            Field   : constant Guikit.Text_Fields.View :=
              (if Editing
               then Guikit.Text_Fields.View_Of (Value, Focused_Caret (P), Text_W, LH, Caret_W, Has_Glyph => Has_Glyph)
               else (others => <>));
         begin
            Guikit.Widgets.Draw_Input_Field
              (Rectangles, Clip_Width, Clip_Height, G.Ctrl_X, TY, G.Ctrl_W, TH);
            if F.Enabled then
               Add_Hit (Hit_Text, I, 0, G.Ctrl_X + Field_Inset, TY, Text_W, TH);
            end if;
            if Editing then
               P.Drawn_Field := I;
               P.Scrolled := Field;
               declare
                  From, To : Natural;
               begin
                  Guikit.Text_Fields.Selected_Range (Focused_Text_Field (P), From, To);
                  Guikit.Widgets.Draw_Field_Selection
                    (Rectangles, Clip_Width, Clip_Height, G.Ctrl_X + Field_Inset, VY, Text_W, LH,
                     Value, From, To, Field.Skip_Bytes, LH, Has_Glyph);
               end;
            end if;
            Add_Text (G.Ctrl_X + Field_Inset, VY, Text_W,
                      To_Unbounded_String (Value (Value'First + Field.Skip_Bytes .. Value'Last)),
                      Guikit.Draw.Text_Color, Field.Cut_Columns);
            if Editing then
               Guikit.Widgets.Draw_Caret
                 (Rectangles, Clip_Width, Clip_Height, G.Ctrl_X + Field_Inset + Field.Caret_X, VY, LH, LH);
            end if;
         end;

      when Shortcut =>
         --  A chord box like Text, but edited press-to-capture: a
         --  click on the row arms the field (handled in Click via the
         --  row-level Hit_Focus), and while armed it is drawn with the
         --  selection accent plus a caret so the user sees it is
         --  waiting for a chord.
         declare
            Armed   : constant Boolean := I = P.Capturing;
            TH      : constant Natural := Ctrl_H;
            TY      : constant Natural := Row_Y + (Row_H - TH) / 2;
            VY      : constant Natural := Row_Y + (Row_H - LH) / 2;
            Shown   : constant UString := (if Length (F.Display) > 0 then F.Display else F.Value);
            Text_W  : constant Natural := (if G.Ctrl_W > 2 * Field_Inset then G.Ctrl_W - 2 * Field_Inset else 0);
            Caret_W : constant Natural := Guikit.Layout.Caret_Width (LH);
         begin
            Guikit.Widgets.Draw_Input_Field
              (Rectangles, Clip_Width, Clip_Height, G.Ctrl_X, TY, G.Ctrl_W, TH,
               Active => Armed);
            Add_Text (G.Ctrl_X + Field_Inset, VY, Text_W, Shown,
                      (if F.Enabled then Guikit.Draw.Text_Color
                       else Guikit.Draw.Disabled_Text_Color));
            if Armed then
               --  After the chord, placed as every field's caret is
               --  (Guikit.Text_Fields): mirrored with the frame and kept
               --  inside the field.
               Guikit.Widgets.Draw_Caret
                 (Rectangles, Clip_Width, Clip_Height,
                  G.Ctrl_X + Field_Inset
                  + Guikit.Text_Fields.Caret_X
                      (To_String (Shown), Length (Shown), Text_W, LH, Caret_W, Has_Glyph => Has_Glyph),
                  VY, LH, LH);
            end if;
         end;

      when Buttons =>
         declare
            Count : constant Natural := Natural (F.Option_Labels.Length);

            --  The buttons as a toolbar has them, at the row's right edge.
            procedure Draw_Glyph_Buttons is
               Room  : constant Natural := Natural'Min (Glyph_Room, Content_W / Count);
               Row_X : constant Natural := Content_X + Content_W - Count * Room;
            begin
               for J in 1 .. Count loop
                  declare
                     Area    : constant Guikit.Layout.Toolbar_Button_Area :=
                       Guikit.Layout.Toolbar_Button_Area_Of (Row_X + (J - 1) * Room, Row_Y, Room, Row_H, LH);
                     Over    : constant Boolean :=
                       F.Enabled and then Hover_X >= Area.X and then Hover_X < Area.X + Area.Width
                       and then Hover_Y >= Area.Y and then Hover_Y < Area.Y + Area.Height;
                     Current : constant Boolean :=
                       F.Enabled and then Focused and then I = P.Focused and then J = Focused_Button (P);
                  begin
                     Guikit.Widgets.Draw_Toolbar_Button (Rectangles, Clip_Width, Clip_Height, Area, Hovered => Over);
                     if Current then
                        Guikit.Widgets.Draw_Focus_Ring
                          (Rectangles, Clip_Width, Clip_Height, Area.X, Area.Y, Area.Width, Area.Height);
                     end if;
                     if Over then
                        Pointed_Label := F.Option_Labels.Element (J);
                     end if;
                     P.Glyphs.Append
                       (Placed_Glyph'
                          (Id => F.Option_Icons.Element (J), X => Area.Icon_X, Y => Area.Icon_Y,
                           Size => Area.Icon_Size, Enabled => F.Enabled));
                     Add_Hit (Hit_Button, I, J, Area.X, Area.Y, Area.Width, Area.Height);
                     Accessibility.Append
                       (Guikit.Draw.Accessibility_Node'
                          (Role => Guikit.Draw.Role_Button,
                           X => Area.X, Y => Area.Y, Width => Area.Width, Height => Area.Height,
                           Name => F.Option_Labels.Element (J), Description => F.Label, Enabled => F.Enabled,
                           Focused => Current, others => <>));
                  end;
               end loop;
            end Draw_Glyph_Buttons;
         begin
            if Count > 0 and then Has_Glyphs (F) then
               Draw_Glyph_Buttons;
            elsif Count > 0 and then G.Ctrl_W > 0 then
               declare
                  --  A column too narrow even for the gaps leaves no width.
                  Even_W : constant Natural :=
                    (if G.Ctrl_W > (Count - 1) * Button_Gap then (G.Ctrl_W - (Count - 1) * Button_Gap) / Count else 0);
                  BH : constant Natural := Natural'Min (Row_H, Guikit.Layout.Button_Height (LH));
                  BY : constant Natural := Row_Y + (Row_H - BH) / 2;

                  --  A row with no label of its own is a row of
                  --  actions: its buttons line up at the right edge,
                  --  as dialog buttons do. Buttons share the column
                  --  evenly only where it is too narrow for them.
                  function Natural_W (J : Positive) return Natural is
                    (Guikit.Layout.Button_Width (To_String (F.Option_Labels.Element (J)), LH));

                  function Total_W return Natural is
                     Sum : Natural := (Count - 1) * Button_Gap;
                  begin
                     for J in 1 .. Count loop
                        Sum := Sum + Natural_W (J);
                     end loop;
                     return Sum;
                  end Total_W;

                  Actions : constant Boolean :=
                    Length (F.Label) = 0 and then Total_W <= Content_W;
                  Natural_Fits : constant Boolean := Actions or else Total_W <= G.Ctrl_W;
                  Next_X  : Natural :=
                    (if Actions then Content_X + Content_W - Total_W else G.Ctrl_X);
               begin
                  for J in 1 .. Count loop
                     declare
                        This_W : constant Natural := (if Natural_Fits then Natural_W (J) else Even_W);
                        BX     : constant Natural := Next_X;
                        BW     : constant Natural := This_W;
                     begin
                        Next_X := Next_X + This_W + Button_Gap;
                        Guikit.Widgets.Draw_Button
                          (Rectangles, Text, Clip_Width, Clip_Height, BX, BY, BW, BH,
                           Label       => F.Option_Labels.Element (J),
                           Line_Height => LH,
                           Hovered     =>
                             Hover_X >= BX and then Hover_X < BX + BW
                             and then Hover_Y >= BY and then Hover_Y < BY + BH,
                           Enabled     => F.Enabled);
                        --  The row's highlighted button, while the row has
                        --  the focus, ringed as the keyboard's.
                        if F.Enabled and then Focused and then I = P.Focused and then J = Focused_Button (P) then
                           Guikit.Widgets.Draw_Focus_Ring (Rectangles, Clip_Width, Clip_Height, BX, BY, BW, BH);
                        end if;
                        Add_Hit (Hit_Button, I, J, BX, BY, BW, BH);
                        Accessibility.Append
                          (Guikit.Draw.Accessibility_Node'
                             (Role => Guikit.Draw.Role_Button, X => BX, Y => BY, Width => BW, Height => BH,
                              Name => F.Option_Labels.Element (J), Description => F.Label, Enabled => F.Enabled,
                              Focused => F.Enabled and then Focused and then I = P.Focused
                                and then J = Focused_Button (P),
                              others => <>));
                     end;
                  end loop;
               end;
            end if;
         end;

      when Section =>
         null;
   end case;
end Draw_Control;
