separate (Guikit.Row_Form)
procedure Build_Frame
  (F             : in out Form;
   Title         : UString;
   Close_Label   : UString;
   X             : Natural;
   Y             : Natural;
   Width         : Natural;
   Height        : Natural;
   Clip_Width    : Natural;
   Clip_Height   : Natural;
   Line_Height   : Positive;
   Focused       : Boolean;
   Hover_X       : Integer;
   Hover_Y       : Integer;
   Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
   Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
   Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector;
   Has_Glyph     : access function (Codepoint : Natural) return Boolean := null)
is
   LH        : constant Positive := Line_Height;
   Pad       : constant Natural := Scaled (Settings_Pane_Padding, LH);
   Row_H     : constant Positive := Row_Height (LH);
   Ctrl_H    : constant Natural := Row_H - Scaled (4, LH);
   Gap       : constant Natural := Scaled (8, LH);
   Inset     : constant Natural := Field_Padding (LH);
   Cell_W    : constant Natural := Caret_Advance_Width (LH);
   Bar_W     : constant Natural := Scrollbar_Width (LH);
   Left      : constant Natural := X + Pad;
   Room      : constant Natural :=
     (if Width > Pad + Natural'Max (Pad, Bar_W) then Width - Pad - Natural'Max (Pad, Bar_W) else 0);
   --  A panel too low for a row over its foot scrolls the foot too.
   Moving    : constant Natural :=
     (if Height < Head_Height (LH) + Rows_Height (F, Scrolled_Rows (F) + 1, F.Rows.Last_Index, LH)
                  + Foot_Height (LH) + 2 * Row_H
      then F.Rows.Last_Index else Scrolled_Rows (F));
   End_H     : constant Natural := Rows_Height (F, Moving + 1, F.Rows.Last_Index, LH);
   Rows_Top  : constant Natural := Y + Head_Height (LH);
   Rows_H    : constant Natural :=
     (if Height > Head_Height (LH) + End_H + Foot_Height (LH)
      then Height - Head_Height (LH) - End_H - Foot_Height (LH) else 0);

   --  The open list's box, 0 wide while its row is out of view.
   Listed_At : Hit;

   function Hovers (Left_X, Top_Y, W, H : Natural) return Boolean is
     (Hover_X >= Left_X and then Hover_X < Left_X + W and then Hover_Y >= Top_Y and then Hover_Y < Top_Y + H
      and then not List_Is_Open (F));

   procedure Add_Rect (Left_X, Top_Y, W, H : Natural; Color : Guikit.Draw.Render_Color) is
   begin
      if W > 0 and then H > 0 then
         Rectangles.Append
           (Guikit.Draw.Rectangle_Command'(X => Left_X, Y => Top_Y, Width => W, Height => H, Color => Color));
      end if;
   end Add_Rect;

   procedure Add_Text
     (Left_X, Top_Y, W : Natural;
      Item             : UString;
      Color            : Guikit.Draw.Render_Color;
      Cut_Columns      : Natural := Guikit.Draw.Auto_Cut) is
   begin
      if W > 0 and then Length (Item) > 0 then
         Text.Append
           (Guikit.Draw.Text_Command'
              (X => Left_X, Y => Top_Y, Width => W, Height => LH, Text => Item, Color => Color,
               Cut_Columns => Cut_Columns, others => <>));
      end if;
   end Add_Text;

   --  A node for a screen reader of the control Item drawn at Where.
   procedure Add_Node
     (Role     : Guikit.Draw.Accessibility_Role;
      Item     : Cell;
      Where    : Hit;
      Says     : UString := Null_Unbounded_String;
      Selected : Boolean := False) is
   begin
      Accessibility.Append
        (Guikit.Draw.Accessibility_Node'
           (Role        => Role, X => Where.X, Y => Where.Y, Width => Where.W, Height => Where.H,
            Name        => (if Length (Item.Name) > 0 then Item.Name else Item.Value),
            Description => Says,
            Enabled     => Item.Enabled,
            Selected    => Selected,
            Focused     => Focused and then Where.At_Place = F.Focus and then not List_Is_Open (F)));
   end Add_Node;

   procedure Draw_Entry (Item : Cell; Where : Hit; Text_Y : Natural) is
      Text_X  : constant Natural := Where.X + Inset;
      Text_W  : constant Natural := (if Where.W > 2 * Inset then Where.W - 2 * Inset else 0);
      Editing : constant Boolean := Focused and then Where.At_Place = F.Focus;
      Value   : constant String := To_String (Item.Value);
      View    : constant Guikit.Text_Fields.View :=
        (if Editing
         then Guikit.Text_Fields.View_Of
                (Value, F.Edit.Cursor, Text_W, LH, Caret_Width (LH), Has_Glyph => Has_Glyph)
         else (others => <>));
   begin
      Guikit.Widgets.Draw_Input_Field
        (Rectangles, Clip_Width, Clip_Height, Where.X, Where.Y, Where.W, Where.H, Active => Editing);
      if Editing then
         F.Drawn := (Text_X, Where.Y, Text_W, Where.H, LH, View);
         declare
            From, To : Natural;
         begin
            Guikit.Text_Fields.Selected_Range (F.Edit, From, To);
            Guikit.Widgets.Draw_Field_Selection
              (Rectangles, Clip_Width, Clip_Height, Text_X, Text_Y, Text_W, LH, Value, From, To, View.Skip_Bytes, LH,
               Has_Glyph);
         end;
      end if;
      Add_Text
        (Text_X, Text_Y, Text_W, To_Unbounded_String (Value (Value'First + View.Skip_Bytes .. Value'Last)),
         Guikit.Draw.Text_Color, View.Cut_Columns);
      if Editing then
         Guikit.Widgets.Draw_Caret
           (Rectangles, Clip_Width, Clip_Height, Text_X + View.Caret_X, Text_Y, LH, LH);
      end if;
      Add_Node (Guikit.Draw.Role_Text_Input, Item, Where, Says => Item.Value);
   end Draw_Entry;

   procedure Draw_Words (Item : Cell; Where : Hit; Text_Y : Natural) is
      Value : constant String := To_String (Item.Value);
   begin
      if Item.Kind = Sample and then Item.Mark_Last in Item.Mark_First .. Value'Length then
         declare
            Before : constant Natural := Label_Pixel_Width (Value (1 .. Item.Mark_First - 1), Cell_W);
            Marked : constant Natural := Label_Pixel_Width (Value (Item.Mark_First .. Item.Mark_Last), Cell_W);
         begin
            if Before < Where.W then
               Guikit.Widgets.Draw_Match
                 (Rectangles, Clip_Width, Clip_Height, Where.X + Before, Text_Y,
                  Natural'Min (Marked, Where.W - Before), Current => False, Line_Height => LH);
            end if;
         end;
      end if;
      Add_Text
        (Where.X, Text_Y, Where.W, Item.Value,
         (case Item.Look is
             when Plain  => Guikit.Draw.Text_Color,
             when Muted  => Guikit.Draw.Muted_Text_Color,
             when Failed => Guikit.Draw.Error_Text_Color));
      Add_Node (Guikit.Draw.Role_Static_Text, Item, Where, Selected => Item.Mark_Last >= Item.Mark_First);
   end Draw_Words;

   procedure Draw_Row (R : Positive; Row_Y : Natural) is
      Cells : Cell_Vectors.Vector renames F.Rows (R).Cells;
      Count : constant Natural := Cells.Last_Index;
      Avail : constant Natural :=
        (if Count > 0 and then Room > (Count - 1) * Gap then Room - (Count - 1) * Gap else 0);

      --  The width a cell asks for, 0 where it takes what is left.
      function Asked (Item : Cell) return Natural is
        (if Item.Kind = Button then Button_Width (To_String (Item.Value), LH)
         elsif Item.Fills then 0
         elsif Item.Columns > 0
         then Item.Columns * Cell_W + (if Item.Kind in Caption | Sample then 0 else 2 * Inset)
         elsif Item.Kind = Choice then Guikit.Dropdown.Natural_Width (Item.Options, LH)
         else 0);

      Buttons : Natural := 0;   --  what the buttons ask for together
      Boxes   : Natural := 0;   --  the other cells with a width of their own
      Open    : Natural := 0;   --  how many take what is left
   begin
      for Item of Cells loop
         if Item.Kind = Button then
            Buttons := Buttons + Asked (Item);
         elsif Asked (Item) > 0 then
            Boxes := Boxes + Asked (Item);
         else
            Open := Open + 1;
         end if;
      end loop;
      declare
         --  An open cell is never squeezed out: the boxes give way first,
         --  all by the same part.
         Kept   : constant Natural := Natural'Min (Open * 6 * Cell_W, Avail);
         For_Boxes : constant Natural :=
           (if Avail > Buttons + Kept then Avail - Buttons - Kept else 0);
         Shown  : constant Natural := Natural'Min (Boxes, For_Boxes);
         Rest   : constant Natural :=
           (if Open > 0 and then Avail > Buttons + Shown then (Avail - Buttons - Shown) / Open else 0);

         function Width_Of (Item : Cell) return Natural is
           (if Item.Kind = Button then Asked (Item)
            elsif Asked (Item) = 0 then Rest
            elsif Boxes > Shown then Asked (Item) * Shown / Boxes
            else Asked (Item));

         Next_X : Natural := Left;
      begin
         if F.Rows (R).At_End and then Open = 0 and then Avail > Buttons + Shown then
            Next_X := Left + Avail - Buttons - Shown;
         end if;
         for C in 1 .. Count loop
            declare
               Item   : constant Cell := Cells.Element (C);
               Free   : constant Natural := (if Left + Room > Next_X then Left + Room - Next_X else 0);
               Tall   : constant Natural :=
                 (if Item.Kind = Button then Natural'Min (Row_H, Button_Height (LH)) else Ctrl_H);
               Where  : constant Hit :=
                 ((R, C), Next_X, Row_Y + (Row_H - Tall) / 2, Natural'Min (Width_Of (Item), Free), Tall);
               Text_Y : constant Natural := Row_Y + (Row_H - LH) / 2;
               Ringed : constant Boolean := Focused and then Where.At_Place = F.Focus and then not List_Is_Open (F);
            begin
               Next_X := Next_X + Where.W + Gap;
               if Where.W > 0 then
                  case Item.Kind is
                     when Caption | Sample =>
                        Draw_Words (Item, Where, Text_Y);
                     when Entry_Field =>
                        Draw_Entry (Item, Where, Text_Y);
                     when Button =>
                        Guikit.Widgets.Draw_Button
                          (Rectangles, Text, Clip_Width, Clip_Height, Where.X, Where.Y, Where.W, Where.H,
                           Label       => Item.Value,
                           Line_Height => LH,
                           Hovered     => Hovers (Where.X, Where.Y, Where.W, Where.H),
                           Enabled     => Item.Enabled);
                        Add_Node (Guikit.Draw.Role_Button, Item, Where);
                     when Choice =>
                        declare
                           Shown_Text : constant UString :=
                             (if Item.Chosen in 1 .. Item.Options.Last_Index then Item.Options.Element (Item.Chosen)
                              else Null_Unbounded_String);
                           Is_Open : constant Boolean := Where.At_Place = F.Listed;
                        begin
                           Guikit.Dropdown.Draw_Box
                             (Rectangles, Text, Clip_Width, Clip_Height, Where.X, Where.Y, Where.W, Where.H, LH,
                              Shown_Text, Is_Open, Item.Enabled);
                           Add_Node (Guikit.Draw.Role_Combo_Box, Item, Where, Says => Shown_Text,
                                     Selected => Is_Open);
                           if Is_Open then
                              Listed_At := Where;
                           end if;
                        end;
                  end case;
                  if Ringed and then Item.Kind in Button | Choice then
                     Guikit.Widgets.Draw_Focus_Ring
                       (Rectangles, Clip_Width, Clip_Height, Where.X, Where.Y, Where.W, Where.H);
                  end if;
                  if Takes_Keyboard (Item) then
                     F.Hits.Append (Where);
                  end if;
               end if;
            end;
         end loop;
      end;
   end Draw_Row;

   --  Draw rows From .. To from Top down, and say where the last ends.
   procedure Draw_Rows (From, To : Natural; Top : Natural) is
      Row_Y : Natural := Top;
   begin
      for R in From .. To loop
         if F.Rows (R).Line_Above then
            Add_Rect (Left, Row_Y + Line_Room (LH) / 2, Room, 1, Guikit.Draw.Border_Color);
            Row_Y := Row_Y + Line_Room (LH);
         end if;
         Draw_Row (R, Row_Y);
         Row_Y := Row_Y + Row_H;
      end loop;
   end Draw_Rows;

   --  The last scrolled row in view when the first is the one after From.
   function Last_In_View (From : Natural) return Natural is
      Last : Natural := From;
   begin
      while Last < Moving and then Rows_Height (F, From + 1, Last + 1, LH) <= Rows_H loop
         Last := Last + 1;
      end loop;
      return Last;
   end Last_In_View;

   --  Keep the view within the rows, and the focus in it once it moved.
   procedure Settle_View is
   begin
      while F.First > 0 and then Last_In_View (F.First - 1) >= Moving loop
         F.First := F.First - 1;
      end loop;
      F.First := Natural'Min (F.First, Moving);
      if F.Reveal and then F.Focus.Row in 1 .. Moving then
         F.First := Natural'Min (F.First, F.Focus.Row - 1);
         while F.First < F.Focus.Row - 1 and then Last_In_View (F.First) < F.Focus.Row loop
            F.First := F.First + 1;
         end loop;
      end if;
      F.Reveal := False;
      F.In_View := Last_In_View (F.First) - F.First;
   end Settle_View;

   --  How many rows are scrolled off with the last one in view.
   function Last_First return Natural is
      Off : Natural := F.First;
   begin
      while Off < Moving and then Last_In_View (Off) < Moving loop
         Off := Off + 1;
      end loop;
      return Off;
   end Last_First;

   Close : constant Close_Button_Layout := Panel_Close_Button (X, Y, Width, Height, LH);
begin
   Rectangles.Clear;
   Text.Clear;
   Accessibility.Clear;
   F.Hits.Clear;
   F.Drawn := (others => <>);

   F.Moving := Moving;

   Guikit.Widgets.Draw_Drop_Shadow (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, LH);
   Guikit.Widgets.Draw_Menu_Panel (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height);
   Accessibility.Append
     (Guikit.Draw.Accessibility_Node'
        (Role => Guikit.Draw.Role_Dialog, X => X, Y => Y, Width => Width, Height => Height, Name => Title,
         others => <>));
   Add_Text
     (Left, Y + Panel_Edge_Inset (LH),
      (if Width > Pad + Close_Button_Reserve (LH) then Width - Pad - Close_Button_Reserve (LH) else 0), Title,
      Guikit.Draw.Text_Color);

   Settle_View;
   Draw_Rows (F.First + 1, F.First + F.In_View, Rows_Top);
   if Moving < F.Rows.Last_Index and then Height > End_H + Foot_Height (LH) then
      Draw_Rows (Moving + 1, F.Rows.Last_Index, Y + Height - End_H - Foot_Height (LH));
   end if;

   if F.In_View < Moving and then Rows_H > 0 then
      declare
         Track_X  : constant Natural := X + Width - Natural'Min (Width, Bar_W);
         Furthest : constant Natural := Last_First;
         Thumb    : constant Scrollbar_Thumb :=
           Calculate_Scrollbar_Thumb
             (Track_Length    => Rows_H,
              Visible_Amount  => F.In_View,
              Total_Amount    => Moving,
              Scroll_Position => F.First,
              Max_Scroll      => Furthest,
              Min_Length      => Scrollbar_Min_Thumb (LH));
      begin
         Guikit.Widgets.Draw_Scrollbar
           (Rectangles, Clip_Width, Clip_Height,
            Track_X      => Track_X,
            Track_Y      => Rows_Top,
            Track_Length => Rows_H,
            Thumb        => Thumb,
            Line_Height  => LH);
         Guikit.Scroll_Bars.Place
           (F.Bar, Track_X, Rows_Top, Bar_W, Rows_H, Thumb, Page => Natural'Max (1, F.In_View),
            Furthest => Furthest);
      end;
   else
      Guikit.Scroll_Bars.Remove (F.Bar);
   end if;

   if Close.Visible then
      Guikit.Widgets.Draw_Close_Button
        (Rectangles, Text, Clip_Width, Clip_Height, Close.X, Close.Y, Close.Width, Close.Height, LH,
         Hovered => Hovers (Close.X, Close.Y, Close.Width, Close.Height));
      Accessibility.Append
        (Guikit.Draw.Accessibility_Node'
           (Role => Guikit.Draw.Role_Button, X => Close.X, Y => Close.Y, Width => Close.Width,
            Height => Close.Height, Name => Close_Label, others => <>));
   end if;

   if List_Is_Open (F) then
      if Listed_At.W = 0 then
         Close_List (F);
      else
         declare
            Item : constant Cell := Cell_At (F, F.Listed);
         begin
            --  In the whole frame's height, as a long list may leave the panel.
            Guikit.Dropdown.Draw_List
              (F.List, Item.Options, Item.Chosen, Rectangles, Text, Accessibility,
               Name          => Item.Name,
               Box_X         => Listed_At.X,
               Box_Y         => Listed_At.Y,
               Box_Width     => Listed_At.W,
               Box_Height    => Listed_At.H,
               Region_X      => X,
               Region_Y      => 0,
               Region_Width  => Width,
               Region_Height => Clip_Height,
               Line_Height   => LH,
               Hover_X       => Hover_X,
               Hover_Y       => Hover_Y);
         end;
         if not Guikit.Dropdown.Is_Open (F.List) then
            F.Listed := Nowhere;
         end if;
      end if;
   end if;
end Build_Frame;
