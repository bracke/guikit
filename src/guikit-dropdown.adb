with Guikit.Layout;
with Guikit.Sort_Keys;
with Guikit.Utf8;
with Guikit.Widgets;

package body Guikit.Dropdown is

   use Ada.Strings.Unbounded;

   --  The most options in view at once: a longer list scrolls.
   Max_Rows : constant := 12;

   --  Sizes at Guikit.Layout.Reference_Line_Height, scaled with the text.
   Inset_Base : constant Natural := 8;
   Gap_Base   : constant Natural := 6;   --  added to a line for a row
   Mark_Base  : constant Natural := 3;

   function Inset (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (Inset_Base, Line_Height));

   --  The half width of the box's arrow: it is twice that wide, less one.
   function Arrow_Half (Line_Height : Positive) return Positive is
     (Natural'Max (2, Guikit.Layout.Scaled (5, Line_Height)));

   --  What the arrow takes at the end of the box, its insets included.
   function Arrow_Width (Line_Height : Positive) return Natural is
     (2 * Arrow_Half (Line_Height) - 1 + 2 * Inset (Line_Height));

   function Widest_Label (Labels : Label_Vectors.Vector; Line_Height : Positive) return Natural is
      Widest : Natural := 0;
   begin
      for Label of Labels loop
         Widest := Natural'Max (Widest, Guikit.Utf8.Display_Units (To_String (Label)));
      end loop;
      return Widest * Guikit.Layout.Caret_Advance_Width (Line_Height);
   end Widest_Label;

   function Fitted (Label : UString; Width : Natural; Line_Height : Positive) return UString is
     (Guikit.Widgets.Fitted_Text (Label, Width / Guikit.Layout.Caret_Advance_Width (Line_Height)));

   function Max_First (List : List_State) return Natural is
     (if List.Count > List.Rows then List.Count - List.Rows else 0);

   procedure Move_To (List : in out List_State; Option : Integer) is
   begin
      List.Highlight := Integer'Max (1, Integer'Min (Option, List.Count));
      List.Reveal := True;
   end Move_To;

   procedure Open (List : in out List_State; Count : Natural; Current : Natural) is
   begin
      List := (others => <>);
      if Count > 0 then
         List.Opened := True;
         List.Count := Count;
         Move_To (List, Current);
      end if;
   end Open;

   procedure Close (List : in out List_State) is
   begin
      List.Opened := False;
   end Close;

   function Opens (Key : Guikit.Input.Key_Code; Modifiers : Guikit.Input.Modifier_Set) return Boolean is
      use type Guikit.Input.Modifier_Set;
      Alt_Only : constant Guikit.Input.Modifier_Set := [Guikit.Input.Alt_Key => True, others => False];
   begin
      return
        (Key in Guikit.Input.Key_Return | Guikit.Input.Key_Space and then Modifiers = Guikit.Input.No_Modifiers)
        or else (Key in Guikit.Input.Key_Down and then Modifiers = Alt_Only);
   end Opens;

   function Handle_Key
     (List      : in out List_State;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set) return Outcome
   is
      use type Guikit.Input.Modifier_Set;
      Alt_Only   : constant Guikit.Input.Modifier_Set := [Guikit.Input.Alt_Key => True, others => False];
      Shift_Only : constant Guikit.Input.Modifier_Set := [Guikit.Input.Shift_Key => True, others => False];
   begin
      if not List.Opened then
         return Ignored;
      elsif (Modifiers = Alt_Only and then Key in Guikit.Input.Key_Up | Guikit.Input.Key_Down)
        or else (Modifiers = Shift_Only and then Key in Guikit.Input.Key_Tab)
      then
         Close (List);
         return Dismissed;
      elsif Modifiers /= Guikit.Input.No_Modifiers then
         return Ignored;
      end if;
      case Key is
         when Guikit.Input.Key_Up =>
            Move_To (List, List.Highlight - 1);
         when Guikit.Input.Key_Down =>
            Move_To (List, List.Highlight + 1);
         when Guikit.Input.Key_Page_Up =>
            Move_To (List, List.Highlight - List.Rows);
         when Guikit.Input.Key_Page_Down =>
            Move_To (List, List.Highlight + List.Rows);
         when Guikit.Input.Key_Home =>
            Move_To (List, 1);
         when Guikit.Input.Key_End =>
            Move_To (List, List.Count);
         when Guikit.Input.Key_Return | Guikit.Input.Key_Space =>
            Close (List);
            return Chosen;
         when Guikit.Input.Key_Escape | Guikit.Input.Key_Tab =>
            Close (List);
            return Dismissed;
         when Guikit.Input.Key_Left | Guikit.Input.Key_Right =>
            --  Taken, or the closed box's step would change the value beneath
            --  its open list.
            null;
         when others =>
            return Ignored;
      end case;
      return Updated;
   end Handle_Key;

   procedure Type_Text (List : in out List_State; Labels : Label_Vectors.Vector; Text : String) is
      Wanted : constant String := Guikit.Sort_Keys.Fold_For_Sort (Text);
      Count  : constant Natural := Natural'Min (List.Count, Natural (Labels.Length));
   begin
      if not List.Opened or else Wanted = "" or else Count = 0 then
         return;
      end if;
      for Step in 1 .. Count loop
         declare
            Option : constant Positive := (List.Highlight - 1 + Step) mod Count + 1;
            Label  : constant String := Guikit.Sort_Keys.Fold_For_Sort (To_String (Labels (Option)));
         begin
            if Label'Length >= Wanted'Length
              and then Label (Label'First .. Label'First + Wanted'Length - 1) = Wanted
            then
               Move_To (List, Option);
               return;
            end if;
         end;
      end loop;
   end Type_Text;

   procedure Scroll (List : in out List_State; Rows : Integer) is
      --  Bounded before the sum, which a huge step would overflow.
      Step : constant Integer := Integer'Max (-List.Count, Integer'Min (Rows, List.Count));
   begin
      if List.Opened then
         List.First := Integer'Max (0, Integer'Min (List.First + Step, Max_First (List)));
         List.Reveal := False;
      end if;
   end Scroll;

   procedure Press_Scrollbar (List : in out List_State; X, Y : Integer; Taken : out Boolean) is
   begin
      Taken := False;
      if List.Opened then
         Guikit.Scroll_Bars.Press (List.Bar, X, Y, List.First, Taken);
         List.Reveal := List.Reveal and then not Taken;
      end if;
   end Press_Scrollbar;

   procedure Drag_Scrollbar (List : in out List_State; Y : Integer) is
   begin
      if List.Opened then
         Guikit.Scroll_Bars.Drag (List.Bar, Y, List.First);
      end if;
   end Drag_Scrollbar;

   function Click (List : in out List_State; X : Integer; Y : Integer) return Outcome is
   begin
      if not List.Opened then
         return Ignored;
      elsif X < List.X or else X >= List.X + List.W
        or else Y < List.Y or else Y >= List.Y + List.Rows * List.Row_H
      then
         Close (List);
         return Dismissed;
      elsif X >= List.X + List.W - List.Bar_W then
         declare
            Taken : Boolean;
         begin
            Press_Scrollbar (List, X, Y, Taken);
         end;
         return Updated;
      else
         List.Highlight := List.First + (Y - List.Y) / List.Row_H + 1;
         Close (List);
         return Chosen;
      end if;
   end Click;

   function Natural_Width (Labels : Label_Vectors.Vector; Line_Height : Positive) return Natural is
     (Widest_Label (Labels, Line_Height) + Inset (Line_Height) + Arrow_Width (Line_Height));

   procedure Draw_Box
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive;
      Label       : UString;
      Open        : Boolean;
      Enabled     : Boolean := True)
   is
      Ink     : constant Guikit.Draw.Render_Color :=
        (if Enabled then Guikit.Draw.Text_Color else Guikit.Draw.Disabled_Text_Color);
      Half    : constant Positive := Arrow_Half (Line_Height);
      Taken   : constant Natural := Inset (Line_Height) + Arrow_Width (Line_Height);
      Label_W : constant Natural := (if Width > Taken then Width - Taken else 0);
      Label_Y : constant Natural := Y + (if Height > Line_Height then (Height - Line_Height) / 2 else 0);
      Shown   : constant UString := Fitted (Label, Label_W, Line_Height);
   begin
      Guikit.Widgets.Draw_Input_Field
        (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height,
         Active => Open);
      if Length (Shown) > 0 and then X < Clip_Width and then Label_Y < Clip_Height then
         Text.Append
           (Guikit.Draw.Text_Command'
              (X => X + Inset (Line_Height), Y => Label_Y, Width => Label_W, Height => Line_Height,
               Text => Shown, Color => Ink, Truncated => Shown /= Label, others => <>));
      end if;
      --  The arrow, a triangle pointing down: one row of pixels at a time,
      --  so it needs no glyph of the font and mirrors with the frame.
      if Width >= Arrow_Width (Line_Height) and then Height >= Half then
         for Row in 0 .. Half - 1 loop
            declare
               Left : constant Natural := X + Width - Arrow_Width (Line_Height) + Inset (Line_Height) + Row;
               Top  : constant Natural := Y + (Height - Half) / 2 + Row;
               Span : constant Natural := Guikit.Widgets.Clipped_Size (Left, 2 * (Half - Row) - 1, Clip_Width);
            begin
               if Span > 0 and then Top < Clip_Height then
                  Rectangles.Append
                    (Guikit.Draw.Rectangle_Command'
                       (X => Left, Y => Top, Width => Span, Height => 1, Color => Ink));
               end if;
            end;
         end loop;
      end if;
   end Draw_Box;

   procedure Draw_List
     (List          : in out List_State;
      Labels        : Label_Vectors.Vector;
      Current       : Natural;
      Rectangles    : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : in out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Name          : UString;
      Box_X         : Natural;
      Box_Y         : Natural;
      Box_Width     : Natural;
      Box_Height    : Natural;
      Region_X      : Natural;
      Region_Y      : Natural;
      Region_Width  : Natural;
      Region_Height : Natural;
      Line_Height   : Positive;
      Hover_X       : Integer;
      Hover_Y       : Integer)
   is
      Border  : constant := 1;
      Row_H   : constant Positive := Line_Height + Guikit.Layout.Scaled (Gap_Base, Line_Height);
      Right   : constant Natural := Region_X + Region_Width;
      Bottom  : constant Natural := Region_Y + Region_Height;
      Box_End : constant Natural := Box_Y + Box_Height;

      --  How many options fit in a height, the border taken off.
      function Fitting (Height : Natural) return Natural is
        (if Height > 2 * Border then (Height - 2 * Border) / Row_H else 0);

      Below   : constant Natural := Fitting (if Bottom > Box_End then Bottom - Box_End else 0);
      Above   : constant Natural := Fitting (if Box_Y > Region_Y then Box_Y - Region_Y else 0);
      Wanted  : Natural;
      Upwards : Boolean;
      Outer_X, Outer_Y, Outer_W, Outer_H : Natural;
   begin
      if not List.Opened then
         return;
      end if;
      List.Count := Natural (Labels.Length);
      if List.Count = 0 or else Fitting (Region_Height) = 0 then
         --  Nothing to show, or no room for a single option.
         Close (List);
         return;
      end if;
      List.Highlight := Natural'Max (1, Natural'Min (List.Highlight, List.Count));

      Wanted := Natural'Min (List.Count, Max_Rows);
      Upwards := Below < Wanted and then Above > Below;
      List.Rows := Natural'Max (1, Natural'Min (Wanted, (if Upwards then Above else Below)));
      List.Row_H := Row_H;
      List.Bar_W := (if List.Count > List.Rows then Guikit.Layout.Scrollbar_Width (Line_Height) else 0);

      Outer_W :=
        Natural'Min
          (Region_Width,
           Natural'Max
             (Box_Width, Widest_Label (Labels, Line_Height) + 2 * Inset (Line_Height) + List.Bar_W + 2 * Border));
      Outer_H := List.Rows * Row_H + 2 * Border;
      --  The end edges line up; a list wider than its box grows to the left.
      Outer_X := Natural'Max (Region_X, Natural'Max (Natural'Min (Box_X + Box_Width, Right), Outer_W) - Outer_W);
      Outer_Y :=
        (if Upwards then Box_Y - Natural'Min (Box_Y, Outer_H)
         else Natural'Min (Box_End, Bottom - Outer_H));
      List.X := Outer_X + Border;
      List.Y := Outer_Y + Border;
      List.W := (if Outer_W > 2 * Border then Outer_W - 2 * Border else 0);

      if List.Reveal then
         if List.Highlight <= List.First then
            List.First := List.Highlight - 1;
         elsif List.Highlight > List.First + List.Rows then
            List.First := List.Highlight - List.Rows;
         end if;
         List.Reveal := False;
      end if;
      List.First := Natural'Min (List.First, Max_First (List));

      --  Only a pointer that moved highlights: the one that opened the list,
      --  or rests while the keys move the highlight, does not.
      if List.Seen and then (Hover_X /= List.Seen_X or else Hover_Y /= List.Seen_Y)
        and then Hover_X >= List.X and then Hover_X < List.X + List.W - List.Bar_W
        and then Hover_Y >= List.Y and then Hover_Y < List.Y + List.Rows * Row_H
      then
         List.Highlight := List.First + (Hover_Y - List.Y) / Row_H + 1;
      end if;
      List.Seen := True;
      List.Seen_X := Hover_X;
      List.Seen_Y := Hover_Y;

      Guikit.Widgets.Draw_Drop_Shadow
        (Rectangles, Right, Bottom, Outer_X, Outer_Y, Outer_W, Outer_H, Line_Height);
      --  An opaque box that also drops the text under it.
      Guikit.Widgets.Draw_Tooltip_Box
        (Rectangles, Text, Right, Bottom, Outer_X, Outer_Y, Outer_W, Outer_H);
      Accessibility.Append
        (Guikit.Draw.Accessibility_Node'
           (Role => Guikit.Draw.Role_List, X => Outer_X, Y => Outer_Y, Width => Outer_W, Height => Outer_H,
            Name => Name, others => <>));

      for Row in 0 .. List.Rows - 1 loop
         declare
            Option : constant Positive := List.First + Row + 1;
            Row_Y  : constant Natural := List.Y + Row * Row_H;
            Row_W  : constant Natural := (if List.W > List.Bar_W then List.W - List.Bar_W else 0);
            Text_W : constant Natural :=
              (if Row_W > 2 * Inset (Line_Height) then Row_W - 2 * Inset (Line_Height) else 0);
            Shown  : constant UString := Fitted (Labels (Option), Text_W, Line_Height);
         begin
            if Option = List.Highlight and then Row_W > 0 then
               Rectangles.Append
                 (Guikit.Draw.Rectangle_Command'
                    (X => List.X, Y => Row_Y, Width => Row_W, Height => Row_H, Color => Guikit.Draw.Hover_Color));
               --  Outlined as a panel's focused row is: the hover colour alone
               --  is faint in the high-contrast theme.
               Guikit.Widgets.Draw_Focus_Ring
                 (Rectangles, Right, Bottom, List.X, Row_Y, Row_W, Row_H);
            end if;
            if Option = Current and then Row_W > 0 then
               Rectangles.Append
                 (Guikit.Draw.Rectangle_Command'
                    (X => List.X, Y => Row_Y,
                     Width => Natural'Min (Row_W, Guikit.Layout.Scaled (Mark_Base, Line_Height)), Height => Row_H,
                     Color => Guikit.Draw.Selection_Color));
            end if;
            if Length (Shown) > 0 then
               Text.Append
                 (Guikit.Draw.Text_Command'
                    (X => List.X + Inset (Line_Height), Y => Row_Y + (Row_H - Line_Height) / 2, Width => Text_W,
                     Height => Line_Height, Text => Shown, Color => Guikit.Draw.Text_Color,
                     Truncated => Shown /= Labels (Option), others => <>));
            end if;
            Accessibility.Append
              (Guikit.Draw.Accessibility_Node'
                 (Role => Guikit.Draw.Role_List_Item, X => List.X, Y => Row_Y, Width => Row_W, Height => Row_H,
                  Name => Labels (Option), Selected => Option = Current, Focused => Option = List.Highlight,
                  others => <>));
         end;
      end loop;

      if List.Bar_W > 0 then
         declare
            Track : constant Natural := List.Rows * Row_H;
            Thumb : constant Guikit.Layout.Scrollbar_Thumb :=
              Guikit.Layout.Calculate_Scrollbar_Thumb
                (Track_Length    => Track,
                 Visible_Amount  => List.Rows,
                 Total_Amount    => List.Count,
                 Scroll_Position => List.First,
                 Max_Scroll      => Max_First (List),
                 Min_Length      => Guikit.Layout.Scrollbar_Min_Thumb (Line_Height));
         begin
            Guikit.Scroll_Bars.Place
              (List.Bar, List.X + List.W - Natural'Min (List.W, List.Bar_W), List.Y, List.Bar_W, Track, Thumb,
               Page => List.Rows, Furthest => Max_First (List));
            Guikit.Widgets.Draw_Scrollbar
              (Rectangles, Right, Bottom,
               Track_X      => List.X + List.W - Natural'Min (List.W, List.Bar_W),
               Track_Y      => List.Y,
               Track_Length => Track,
               Thumb        => Thumb,
               Line_Height  => Line_Height,
               Room         => List.W);
         end;
      else
         Guikit.Scroll_Bars.Remove (List.Bar);
      end if;
   end Draw_List;

end Guikit.Dropdown;
