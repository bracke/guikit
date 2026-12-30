separate (Guikit.Settings_Panel)
procedure Build_Frame
  (P             : in out Panel;
   Region_X      : Natural;
   Region_Y      : Natural;
   Region_Width  : Natural;
   Region_Height : Natural;
   Clip_Width    : Natural;
   Clip_Height   : Natural;
   Focused       : Boolean;
   Hover_X       : Integer;
   Hover_Y       : Integer;
   Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
   Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
   Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector;
   Has_Glyph     : access function (Codepoint : Natural) return Boolean := null;
   Tooltip_Ready : Boolean := True)
is
   LH        : constant Positive := P.Config.Line_Height;
   --  The panel's spacing grows with its text (a 2x display, a larger font).
   Pad       : constant Natural  := Guikit.Layout.Scaled (Guikit.Layout.Settings_Pane_Padding, LH);
   Row_Gap   : constant Natural  := Guikit.Layout.Scaled (Guikit.Layout.Settings_Row_Gap, LH);
   Row_H     : constant Natural  := LH + Row_Gap;
   --  The rest of the chrome, at the reference line height, scaled alike:
   --  the scrollbar, a text field's (and a stepper value's) inset, the gap
   --  between buttons, and the title and close button's inset from the panel's top edge.
   Bar_W     : constant Natural  := Guikit.Layout.Scrollbar_Width (LH);
   Field_Inset : constant Natural := Guikit.Layout.Field_Padding (LH);
   Button_Gap  : constant Natural := Guikit.Layout.Scaled (4, LH);
   Edge_Inset  : constant Natural := Guikit.Layout.Panel_Edge_Inset (LH);
   --  Shared height for interactive controls: fill the row band (leaving a
   --  small margin) so fields and buttons are comfortably tall, not a short
   --  fraction of the line height.
   Ctrl_H    : constant Natural  := Row_H - Guikit.Layout.Scaled (4, LH);
   Cell_W    : constant Natural  := Guikit.Layout.Caret_Advance_Width (LH);
   N         : constant Natural  := Natural (P.Fields.Length);
   Tab_Count : constant Natural  := Section_Count (P);
   Content_X : constant Natural  := Region_X + Pad;
   --  The scrollbar stands at the panel's edge within the right padding, which
   --  is as wide as the bar at least, so the content clears it.
   Right_Pad : constant Natural  := Natural'Max (Pad, Bar_W);
   Content_W : constant Natural  :=
     (if Region_Width > Pad + Right_Pad then Region_Width - Pad - Right_Pad else 0);

   --  How many sections row Row (0-based) of Rows holds: the sections split
   --  as evenly as they go, any extra one going to the earlier rows.
   function Row_Size (Row, Rows : Natural) return Natural is
     (Tab_Count / Rows + (if Row < Tab_Count mod Rows then 1 else 0));

   --  Whether a row of Buttons is drawn as glyphs, and the room each takes.
   function Has_Glyphs (F : Field) return Boolean is
     (not F.Option_Icons.Is_Empty and then F.Option_Icons.Last_Index = F.Option_Labels.Last_Index);
   Glyph_Room : constant Natural := Guikit.Layout.Scaled (Guikit.Layout.Toolbar_Button_Width, LH);

   --  The unstretched width a field's control needs. The value column is
   --  sized to the widest control across every section, so it stays put when
   --  switching sections.
   function Control_Width (F : Field) return Natural is separate;

   --  Where this frame places its parts, worked out once before any is drawn.
   type Frame_Geometry is record
      --  The section tabs: how many rows they take, their height and top.
      Tab_Rows   : Natural := 0;
      Switch_H   : Natural := 0;
      Switch_Y   : Natural := 0;
      --  The title's top and width, clear of the close button.
      Title_Y    : Natural := 0;
      Title_W    : Natural := 0;
      --  The field rows' top and bottom, and the height between them.
      Rows_Top   : Natural := 0;
      Rows_Bot   : Natural := 0;
      Avail_H    : Natural := 0;
      --  The footer: whether it shows the status line (else the focused
      --  field's help), its lines wrapped to the content width, its height.
      Has_Status : Boolean := False;
      Foot_Lines : UString_Vectors.Vector;
      Foot_H     : Natural := 0;
      --  The label column's width and the value column's left edge and width.
      Label_W    : Natural := 0;
      Ctrl_X     : Natural := 0;
      Ctrl_W     : Natural := 0;
      --  The focused row's highlight and its accent bar.
      Hl_X       : Natural := 0;
      Hl_W       : Natural := 0;
      Accent_X   : Natural := 0;
      Accent_W   : Natural := 0;
      --  The gap between the preamble (the action buttons) and the section.
      Group_Gap  : Natural := 0;
   end record;

   function Compute_Geometry return Frame_Geometry is separate;

   G : constant Frame_Geometry := Compute_Geometry;
   --  Field indices rendered as rows now (preamble + active section), compact.
   Visible   : Index_Array (1 .. Natural'Max (1, N)) := (others => 0);
   Vis_N     : Natural := 0;
   --  Number of leading visible rows belonging to the preamble (Section 0),
   --  which precede all of the active section's rows.
   Preamble_Rows : Natural := 0;

   --  Whether the row of the Dropdown whose list is open is in view.
   List_Shown : Boolean := False;

   --  A Dropdown's value as its list shows it.
   function Shown_Option (F : Field) return UString is
     (if Option_Index (F) in 1 .. Natural (F.Option_Labels.Length)
      then F.Option_Labels.Element (Option_Index (F)) else F.Value);

   --  The label of the glyph button under the pointer.
   Pointed_Label : UString;

   --  Leave out the glyphs under what was drawn since First.
   procedure Drop_Covered_Glyphs (First : Positive) is
   begin
      for Index in reverse 1 .. P.Glyphs.Last_Index loop
         declare
            Glyph : constant Placed_Glyph := P.Glyphs (Index);
         begin
            if (for some Over in First .. Rectangles.Last_Index =>
                  Rectangles (Over).X < Glyph.X + Glyph.Size
                  and then Glyph.X < Rectangles (Over).X + Rectangles (Over).Width
                  and then Rectangles (Over).Y < Glyph.Y + Glyph.Size
                  and then Glyph.Y < Rectangles (Over).Y + Rectangles (Over).Height)
            then
               P.Glyphs.Delete (Index);
            end if;
         end;
      end loop;
   end Drop_Covered_Glyphs;

   First_Above : Positive;

   procedure Add_Rect (X, Y, W, H : Natural; Color : Guikit.Draw.Render_Color) is
   begin
      if W > 0 and then H > 0 then
         Rectangles.Append
           (Guikit.Draw.Rectangle_Command'(X => X, Y => Y, Width => W, Height => H, Color => Color));
      end if;
   end Add_Rect;

   procedure Add_Text
     (X, Y, W     : Natural;
      S           : UString;
      Color       : Guikit.Draw.Render_Color;
      Cut_Columns : Natural := Guikit.Draw.Auto_Cut) is
   begin
      if W > 0 and then Length (S) > 0 then
         Text.Append
           (Guikit.Draw.Text_Command'
              (X => X, Y => Y, Width => W, Height => LH, Text => S, Color => Color, Cut_Columns => Cut_Columns,
               others => <>));
      end if;
   end Add_Text;

   procedure Add_Hit (Kind : Hit_Kind; Field_Index, Option, X, Y, W, H : Natural) is
   begin
      P.Hits.Append
        (Hit_Rect'(Kind => Kind, Field_Index => Field_Index, Option => Option,
                   X => X, Y => Y, W => W, H => H));
   end Add_Hit;

   --  The frame's parts, each its own subunit, drawn in this order (later parts
   --  sit above earlier ones): the panel chrome, the section tabs, the field
   --  rows, the footer, the scrollbar, the close button, the tab tooltip and a
   --  Dropdown's open list.
   procedure Draw_Chrome is separate;
   procedure Draw_Tabs is separate;
   procedure Draw_Control (I : Positive; F : Field; Row_Y : Natural) is separate;
   procedure Draw_Rows is separate;
   procedure Draw_Footer is separate;
   procedure Draw_Scrollbar is separate;
   procedure Draw_Close_Button is separate;
   procedure Draw_Switch_Tooltip is separate;
   procedure Draw_Open_List is separate;

   procedure Update_Rows is separate;
begin
   --  Out vectors are passed by reference: drop what the caller's held.
   Rectangles.Clear;
   Text.Clear;
   Accessibility.Clear;
   P.Hits.Clear;
   P.Glyphs.Clear;
   P.Drawn_Field := 0;
   Update_Rows;

   Draw_Chrome;
   Draw_Tabs;
   Draw_Rows;
   Draw_Footer;
   Draw_Scrollbar;
   Draw_Close_Button;
   First_Above := Rectangles.Last_Index + 1;
   Draw_Switch_Tooltip;
   if Tooltip_Ready and then P.Listed = 0 and then Length (Pointed_Label) > 0 then
      Guikit.Widgets.Draw_Hover_Tooltip
        (Rectangles, Text, Clip_Width, Clip_Height,
         Pointer_X   => Natural (Hover_X),
         Pointer_Y   => Natural (Hover_Y),
         Label       => To_String (Pointed_Label),
         Line_Height => LH);
   end if;
   Draw_Open_List;
   Drop_Covered_Glyphs (First_Above);
end Build_Frame;
