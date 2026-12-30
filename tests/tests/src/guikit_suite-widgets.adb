with Ada.Containers;
with Ada.Strings.Unbounded;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Layout;
with Guikit.Draw;
with Guikit.Menu_Tree;
with Guikit.Widgets;

--  Unit tests for the domain-free widget draw procedures. Each test calls one
--  Draw_* procedure directly on fresh Guikit.Draw command vectors and asserts
--  the emitted rectangle and text commands: their count, coordinates, colors,
--  and order, plus the clipping rule that a zero clip or an off-screen
--  coordinate drops the command.
package body Guikit_Suite.Widgets is

   use AUnit.Assertions;
   use Guikit.Draw;
   use Guikit.Widgets;
   use type Ada.Containers.Count_Type;

   package U renames Ada.Strings.Unbounded;

   Big : constant Natural := 1000;
   --  A clip window large enough that nothing clips in most tests.

   type Widgets_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Widgets_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Widgets_Test_Case);

   procedure Test_Focus_Ring (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Drop_Shadow (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Close_Button (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Scrollbar (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Menu_Panel (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Menu_Row (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Tooltip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Caret (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Marquee (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Input_Field (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Clipping_And_Fitting (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Toolbar_Elements (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Palette_Row (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Toggle (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Number_Stepper (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Button (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Menu_Tree_Button_Scaling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Meter_Huge_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Number of rectangle commands in a vector, as a plain Natural.
   function Count (V : Rectangle_Command_Vectors.Vector) return Natural is
     (Natural (V.Length));

   --  Number of text commands in a vector, as a plain Natural.
   function Count (V : Text_Command_Vectors.Vector) return Natural is
     (Natural (V.Length));

   overriding function Name (T : Widgets_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit widget draw commands");
   end Name;

   overriding procedure Register_Tests (T : in out Widgets_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Focus_Ring'Access, "Draw_Focus_Ring emits a double ring, one ring at a corner, none when empty");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Drop_Shadow'Access, "Draw_Drop_Shadow emits two offset bands and drops off-screen ones");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Close_Button'Access, "Draw_Close_Button emits a fill, border and optional glyph");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Scrollbar'Access, "Draw_Scrollbar emits track, thumb and grip when tall enough");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Menu_Panel'Access, "Draw_Menu_Panel emits a fill and four border edges");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Menu_Row'Access, "Draw_Menu_Row emits a separator or a highlight-plus-label command row");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Tooltip'Access, "Draw_Tooltip emits a box, border and label");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Caret'Access, "Draw_Caret emits one rectangle and drops on a zero or off-screen clip");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Marquee'Access, "Draw_Marquee emits a fill and a border");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Input_Field'Access, "Draw_Input_Field emits a fill and a border, nothing when empty");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Palette_Row'Access, "Draw_Palette_Row emits background, accent bar and label/shortcut/description");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Toggle'Access, "Draw_Toggle emits a track, border and a knob that shifts with the on/off state");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Number_Stepper'Access, "Draw_Number_Stepper emits a value box and two flanking button boxes");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Button'Access, "Draw_Button decides its own size, padding and colours");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Menu_Tree_Button_Scaling'Access,
         "Menu_Tree footer buttons pad their labels by the line-height-scaled input padding");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Meter_Huge_Values'Access,
         "Draw_Meter fills in proportion even when the counts times the width pass Long_Long_Integer'Last");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Clipping_And_Fitting'Access,
         "Clipped_Size clips without overflowing and Fitted_Text ellipsises what does not fit");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Toolbar_Elements'Access,
         "a toolbar button's box, a search field and a hover tooltip are drawn by their state");
   end Register_Tests;

   procedure Test_Meter_Huge_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Huge : constant Long_Long_Integer := Long_Long_Integer'Last;
      Rects : Rectangle_Command_Vectors.Vector;
   begin
      --  Half of a saturated capacity on a 200-pixel bar: the product would
      --  overflow, the fill is still half the track.
      Draw_Meter (Rects, Big, Big, 0, 0, 200, 10, Huge / 2, Huge);
      Assert (Count (Rects) = 2, "a half-full meter is a track and a fill");
      Assert (Rects (2).Width in 99 .. 100, "half of Long_Long_Integer'Last fills half the bar");

      --  Everything used fills the whole bar; more than the capacity too.
      Rects.Clear;
      Draw_Meter (Rects, Big, Big, 0, 0, 200, 10, Huge, Huge);
      Assert (Count (Rects) = 2 and then Rects (2).Width = 200, "a full saturated meter fills the bar");

      --  A sliver of a huge capacity rounds down to nothing, without raising.
      Rects.Clear;
      Draw_Meter (Rects, Big, Big, 0, 0, 200, 10, 1, Huge);
      Assert (Count (Rects) = 1, "one byte of a saturated capacity draws only the track");
   end Test_Meter_Huge_Values;

   procedure Test_Focus_Ring (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
   begin
      --  A box clear of the top-left edge draws an inner and an outer border.
      Draw_Focus_Ring (Rects, Big, Big, 10, 10, 20, 15);
      Assert (Count (Rects) = 8, "a focus ring away from the edge is a double border (8 rects)");
      Assert (Rects (1).X = 10 and then Rects (1).Y = 10, "the inner ring's top edge starts at the box origin");
      Assert (Rects (1).Width = 20 and then Rects (1).Height = 1, "the inner top edge is one pixel tall");
      Assert (Rects (1).Color = Selection_Color, "the ring uses the requested color");

      --  A zero-size ring draws nothing.
      Rects.Clear;
      Draw_Focus_Ring (Rects, Big, Big, 10, 10, 0, 15);
      Assert (Count (Rects) = 0, "a zero-width ring draws nothing");

      --  A ring flush against the top-left edge draws only its inner border.
      Rects.Clear;
      Draw_Focus_Ring (Rects, Big, Big, 0, 0, 20, 15);
      Assert (Count (Rects) = 4, "a ring at the top-left corner draws only the inner border");
   end Test_Focus_Ring;

   procedure Test_Drop_Shadow (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
   begin
      Draw_Drop_Shadow (Rects, Big, Big, 10, 10, 20, 15, 20);
      Assert (Count (Rects) = 8, "a drop shadow is four bands, each a horizontal and a vertical strip");
      Assert (Rects (1).X = 13 and then Rects (1).Y = 25, "the bottom strip is offset below the box");
      Assert (Rects (1).Width = 19 and then Rects (1).Height = 2,
              "the innermost bottom strip runs to the corner it shares with the right strip");
      Assert (Rects (2).X = 30 and then Rects (2).Y = 13, "the right strip is offset beside the box");
      Assert (Rects (2).Width = 2 and then Rects (2).Height = 12, "the right strip stops where the bottom begins");
      Assert (Rects (7).Height = 8 and then Rects (8).Width = 8, "the outermost band reaches eight pixels out");

      --  The shadow is chrome: at twice the line height it is twice the size.
      Rects.Clear;
      Draw_Drop_Shadow (Rects, Big, Big, 10, 10, 20, 15, 40);
      Assert (Count (Rects) = 8, "a scaled drop shadow is still four bands");
      Assert (Rects (1).X = 16 and then Rects (1).Y = 25 and then Rects (1).Height = 4,
              "at twice the line height the shadow starts 6 px in, in 4 px steps");
      Assert (Rects (7).Height = 16 and then Rects (8).Width = 16, "and reaches sixteen pixels out");

      --  Both bands fall outside a tiny clip window and are dropped.
      Rects.Clear;
      Draw_Drop_Shadow (Rects, 20, 20, 10, 10, 20, 15, 20);
      Assert (Count (Rects) = 0, "shadow bands off-screen of the clip are dropped");
   end Test_Drop_Shadow;

   procedure Test_Close_Button (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
      Texts : Text_Command_Vectors.Vector;
   begin
      Draw_Close_Button (Rects, Texts, Big, Big, 10, 10, 24, 24, Line_Height => 20);
      Assert (Count (Rects) = 5, "a close button is a fill plus a four-edge border");
      Assert (Rects (1).Color = Pane_Color, "at rest it has the panel's colour");
      Assert (Count (Texts) = 1 and then Texts (1).Color = Text_Color, "its cross is one text command");
      Assert (Texts (1).X - 10 = 34 - (Texts (1).X + Texts (1).Width) and then Texts (1).Y = 12,
              "the cross stands in the middle of the button");

      Rects.Clear;
      Draw_Close_Button (Rects, Texts, Big, Big, 10, 10, 24, 24, Line_Height => 20, Hovered => True);
      Assert (Rects (1).Color = Hover_Color, "it lights up under the pointer");
      Rects.Clear;
      Draw_Close_Button (Rects, Texts, Big, Big, 10, 10, 24, 24, Line_Height => 20, Hovered => True, Pressed => True);
      Assert (Rects (1).Color = Pressed_Color, "it looks pressed while held down");
   end Test_Close_Button;

   procedure Test_Scrollbar (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
   begin
      --  A long thumb draws track + thumb + 3 grips, all of guikit's own size.
      Draw_Scrollbar (Rects, Big, Big, 90, 10, 100, (Length => 30, Offset => 20), Line_Height => 20);
      Assert (Count (Rects) = 5, "a scrollbar is track, thumb and three grip lines");
      Assert (Rects (1).Width = Guikit.Layout.Scrollbar_Width (20) and then Rects (1).Height = 100,
              "the track has the one width of every scrollbar");
      Assert (Rects (2).X = 92 and then Rects (2).Width = Rects (1).Width - 4,
              "the thumb stands in from the track's sides");
      Assert (Rects (2).Y = 30 and then Rects (2).Height = 30, "the thumb is placed along the track");

      --  Lying across, the same bar turned.
      Rects.Clear;
      Draw_Scrollbar
        (Rects, Big, Big, 10, 90, 100, (Length => 30, Offset => 20), Line_Height => 20, Across => True);
      Assert (Rects (1).Height = Guikit.Layout.Scrollbar_Width (20) and then Rects (1).Width = 100
              and then Rects (2).X = 30 and then Rects (2).Width = 30,
              "a bar across is as thick as one down is wide");

      --  A short thumb draws no grip lines.
      Rects.Clear;
      Draw_Scrollbar (Rects, Big, Big, 90, 0, 100, (Length => 5, Offset => 0), Line_Height => 20);
      Assert (Count (Rects) = 2, "a short thumb drops the grip lines");

      --  Nor does a bar with next to no room.
      Rects.Clear;
      Draw_Scrollbar (Rects, Big, Big, 90, 0, 100, (Length => 30, Offset => 0), Line_Height => 20, Room => 2);
      Assert (Count (Rects) = 2 and then Rects (1).Width = 2, "a two-pixel track has no room for a grip");
   end Test_Scrollbar;

   procedure Test_Menu_Panel (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
   begin
      Draw_Menu_Panel (Rects, Big, Big, 10, 10, 50, 40);
      Assert (Count (Rects) = 5, "a menu panel is a fill and four border edges");
      Assert (Rects (1).Color = Pane_Color, "the first rectangle is the panel fill");
      Assert (Rects (1).Width = 50 and then Rects (1).Height = 40, "the fill spans the panel");
      Assert (Rects (2).Color = Border_Color and then Rects (2).Height = 1, "the top border is one pixel tall");
   end Test_Menu_Panel;

   procedure Test_Menu_Row (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
      Texts : Text_Command_Vectors.Vector;
   begin
      --  A separator row is a single one-pixel divider and no label.
      Draw_Menu_Row
        (Rects, Texts, Big, Big, 0, 0, 0, 0,
         Is_Separator => True, Separator_X => 4, Separator_Y => 20, Separator_Width => 40, Highlight => False,
         Label_X => 0, Label_Y => 0, Label_Width => 0, Label_Height => 0,
         Label_Text => U.Null_Unbounded_String, Label_Truncated => False);
      Assert (Count (Rects) = 1 and then Count (Texts) = 0, "a separator row is one divider rectangle");
      Assert (Rects (1).X = 4 and then Rects (1).Y = 20 and then Rects (1).Height = 1,
              "the divider sits at its coordinates and is one pixel tall");

      --  A highlighted command row draws the highlight and the label.
      Rects.Clear;
      Texts.Clear;
      Draw_Menu_Row
        (Rects, Texts, Big, Big, 4, 30, 120, 22,
         Is_Separator => False, Separator_X => 0, Separator_Y => 0, Separator_Width => 0, Highlight => True,
         Label_X => 8, Label_Y => 34, Label_Width => 100, Label_Height => 16,
         Label_Text => U.To_Unbounded_String ("Open"), Label_Truncated => False);
      Assert (Count (Rects) = 1 and then Count (Texts) = 1, "a highlighted command row is a highlight plus a label");
      Assert (Rects (1).Color = Hover_Color, "the highlight uses the highlight color");
      Assert (Texts (1).X = 8 and then Texts (1).Y = 34, "the label sits at its box origin");

      --  A shortcut is a second, quieter text on the label's line.
      Rects.Clear;
      Texts.Clear;
      Draw_Menu_Row
        (Rects, Texts, Big, Big, 4, 30, 120, 22,
         Is_Separator => False, Separator_X => 0, Separator_Y => 0, Separator_Width => 0, Highlight => False,
         Label_X => 8, Label_Y => 34, Label_Width => 60, Label_Height => 16,
         Label_Text => U.To_Unbounded_String ("Open"), Label_Truncated => False,
         Shortcut_X => 90, Shortcut_Width => 30, Shortcut_Text => U.To_Unbounded_String ("F2"));
      Assert (Count (Texts) = 2, "a row with a shortcut is a label and the shortcut");
      Assert (Texts (2).X = 90 and then Texts (2).Y = 34 and then Texts (2).Color = Muted_Text_Color,
              "the shortcut sits on the label's line at its own edge, in the muted colour");

      --  A command row without a highlight draws only the label.
      Rects.Clear;
      Texts.Clear;
      Draw_Menu_Row
        (Rects, Texts, Big, Big, 4, 30, 120, 22,
         Is_Separator => False, Separator_X => 0, Separator_Y => 0, Separator_Width => 0, Highlight => False,
         Label_X => 8, Label_Y => 34, Label_Width => 100, Label_Height => 16,
         Label_Text => U.To_Unbounded_String ("Open"), Label_Truncated => False);
      Assert (Count (Rects) = 0 and then Count (Texts) = 1, "an unhighlighted command row is only its label");
   end Test_Menu_Row;

   procedure Test_Palette_Row (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
      Texts : Text_Command_Vectors.Vector;
   begin
      --  A selected row with a shortcut and a description: background + accent
      --  bar rectangles, and label + shortcut + description text runs.
      Draw_Palette_Row
        (Rects, Texts, Big, Big,
         Row_X => 10, Row_Y => 40, Row_Width => 200, Row_Height => 40,
         Background_Color => Selection_Color, Selected => True, Accent_Color => Border_Color,
         Label_X => 18, Label_Y => 44, Label_Width => 120, Label_Height => 20,
         Label_Text => U.To_Unbounded_String ("Open"), Label_Truncated => False, Label_Color => Text_Color,
         Shortcut_X => 160, Shortcut_Width => 40,
         Shortcut_Text => U.To_Unbounded_String ("Ctrl+O"), Shortcut_Truncated => False,
         Shortcut_Color => Muted_Text_Color,
         Description_Y => 64, Description_Width => 170, Description_Height => 16,
         Description_Text => U.To_Unbounded_String ("Open a file"), Description_Truncated => False,
         Line_Height => 20);
      Assert (Count (Rects) = 2, "a selected row draws its background and a selection accent bar");
      Assert (Count (Texts) = 3, "a full row draws the label, shortcut and description");
      Assert (Rects (2).Width = 3, "the accent bar is three pixels wide");

      --  An unselected row with no shortcut and no description: just the
      --  background rectangle and the label.
      Rects.Clear;
      Texts.Clear;
      Draw_Palette_Row
        (Rects, Texts, Big, Big,
         Row_X => 10, Row_Y => 40, Row_Width => 200, Row_Height => 20,
         Background_Color => Pane_Color, Selected => False, Accent_Color => Border_Color,
         Label_X => 18, Label_Y => 44, Label_Width => 170, Label_Height => 16,
         Label_Text => U.To_Unbounded_String ("Save"), Label_Truncated => False, Label_Color => Text_Color,
         Shortcut_X => 0, Shortcut_Width => 0,
         Shortcut_Text => U.Null_Unbounded_String, Shortcut_Truncated => False, Shortcut_Color => Muted_Text_Color,
         Description_Y => 0, Description_Width => 0, Description_Height => 0,
         Description_Text => U.Null_Unbounded_String, Description_Truncated => False,
         Line_Height => 20);
      Assert (Count (Rects) = 1 and then Count (Texts) = 1, "a bare row is only its background and label");
   end Test_Palette_Row;

   procedure Test_Toggle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
   begin
      --  An "on" toggle: track (on colour) + four border edges + knob, with the
      --  knob pushed toward the right of the track.
      Draw_Toggle
        (Rects, Big, Big, X => 100, Y => 40, Width => 40, Height => 20, Is_On => True);
      Assert (Count (Rects) = 6, "a toggle is a track, four border edges and a knob");
      Assert (Rects (1).Color = Accent_Blue_Color, "the on track uses the on colour");
      Assert (Rects (Rects.Last_Index).X > 120, "the on knob sits toward the right of the track");
      Assert (Rects (Rects.Last_Index).Color = Input_Color, "the on knob uses the knob colour");

      --  An "off" toggle: track uses the off colour and the knob sits left.
      Rects.Clear;
      Draw_Toggle
        (Rects, Big, Big, X => 100, Y => 40, Width => 40, Height => 20, Is_On => False);
      Assert (Rects (1).Color = Input_Color, "the off track uses the off colour");
      Assert (Rects (Rects.Last_Index).X < 110, "the off knob sits toward the left of the track");
      Assert (Rects (Rects.Last_Index).Color = Muted_Text_Color,
              "the off knob takes the border colour, so it never matches the track");
   end Test_Toggle;

   procedure Test_Number_Stepper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
      Texts : Text_Command_Vectors.Vector;
   begin
      Draw_Number_Stepper
        (Rects, Texts, Big, Big,
         Box_Y => 40, Box_Height => 20, Text_Y => 42, Text_Height => 16,
         Value_X => 100, Value_Width => 48, Value_Text => U.To_Unbounded_String ("16"),
         Down_X => 148, Up_X => 188, Button_Width => 40,
         Decrement_Label => U.To_Unbounded_String ("-"), Increment_Label => U.To_Unbounded_String ("+"));
      Assert (Count (Rects) = 15, "three boxes, each a fill and four border edges");
      Assert (Count (Texts) = 3, "the value and the two stepper glyphs");
      Assert (Texts (1).X = 108, "the value label is inset by the padding");
   end Test_Number_Stepper;

   procedure Test_Button (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Label : constant U.Unbounded_String := U.To_Unbounded_String ("Replace");
      Rects : Rectangle_Command_Vectors.Vector;
      Texts : Text_Command_Vectors.Vector;

      procedure Draw (Room : Natural := 500; Hovered, Pressed, On : Boolean := False; Enabled : Boolean := True) is
      begin
         Rects.Clear;
         Texts.Clear;
         Draw_Button
           (Rects, Texts, Big, Big, X => 50, Y => 100, Room_Width => Room, Room_Height => 500,
            Label => Label, Line_Height => 20,
            Hovered => Hovered, Pressed => Pressed, On => On, Enabled => Enabled);
      end Draw;
   begin
      Draw;
      Assert (Count (Rects) = 5, "a button is a fill and four border edges");
      Assert (Count (Texts) = 1, "a button draws its label");
      Assert (Rects (1).Width = Guikit.Layout.Button_Width ("Replace", 20)
              and then Rects (1).Height = Guikit.Layout.Button_Height (20),
              "a button is its own size, however much room it is given");
      Assert (Rects (1).Height > 20, "a button is higher than its line of text");
      Assert (Texts (1).X = 58 and then Texts (1).X + Texts (1).Width + 8 = 50 + Rects (1).Width,
              "the label has the same room on both sides");
      Assert (Texts (1).Y - 100 = 100 + Rects (1).Height - (Texts (1).Y + Texts (1).Height),
              "the label has the same room above and below");
      Assert (not Texts (1).Truncated, "a label with room is whole");
      Assert (Rects (1).Color = Input_Color, "a button at rest has a control's colour");

      Draw (Hovered => True);
      Assert (Rects (1).Color = Hover_Color, "a button lights up under the pointer");
      Draw (Hovered => True, Pressed => True);
      Assert (Rects (1).Color = Pressed_Color, "a button held down looks pressed");
      Draw (On => True);
      Assert (Rects (1).Color = Pressed_Color, "a button whose switch is on looks pressed");
      Draw (Hovered => True, Enabled => False);
      Assert (Rects (1).Color = Input_Color and then Texts (1).Color = Disabled_Text_Color,
              "a disabled button answers no pointer and greys its label");

      Draw (Room => 60);
      Assert (Rects (1).Width = 60 and then Texts (1).Truncated
              and then Texts (1).X >= 58 and then Texts (1).X + Texts (1).Width <= 50 + 60 - 8,
              "a button short of room fits its label with an ellipsis, inside its padding");
   end Test_Button;

   procedure Test_Tooltip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
      Texts : Text_Command_Vectors.Vector;
   begin
      Texts.Append
        (Text_Command'
           (X => 30, Y => 25, Width => 30, Height => 16,
            Text => U.To_Unbounded_String ("covered"), others => <>));
      Texts.Append
        (Text_Command'
           (X => 120, Y => 25, Width => 30, Height => 16,
            Text => U.To_Unbounded_String ("clear"), others => <>));
      Draw_Tooltip
        (Rects, Texts, Big, Big, 20, 20, 80, 24, 24, 24, 72, 16,
         U.To_Unbounded_String ("Hint"), Label_Truncated => False);
      Assert (Count (Rects) = 5, "a tooltip is a fill and a four-edge border");
      Assert (Count (Texts) = 2, "a tooltip hides covered text and draws its label");
      Assert (Rects (1).Color = Pane_Color, "the first rectangle is the tooltip fill");
      Assert (U.To_String (Texts (1).Text) = "clear", "text outside the tooltip remains queued");
      Assert (Texts (2).X = 24 and then Texts (2).Color = Text_Color, "the label sits at its box origin");

      --  The box alone: the same fill and border, the covered text removed,
      --  and no label.
      declare
         Box_Rects : Rectangle_Command_Vectors.Vector;
         Box_Texts : Text_Command_Vectors.Vector;
      begin
         Box_Texts.Append
           (Text_Command'
              (X => 30, Y => 25, Width => 30, Height => 16,
               Text => U.To_Unbounded_String ("covered"), others => <>));
         Draw_Tooltip_Box (Box_Rects, Box_Texts, Big, Big, 20, 20, 80, 24);
         Assert (Count (Box_Rects) = 5, "a tooltip box is a fill and a four-edge border");
         Assert (Count (Box_Texts) = 0, "a tooltip box hides the text it covers and adds none");
         for Index in 1 .. 5 loop
            Assert (Box_Rects (Index) = Rects (Index), "the box matches Draw_Tooltip's rectangles");
         end loop;
      end;
   end Test_Tooltip;

   procedure Test_Caret (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
   begin
      Draw_Caret (Rects, Big, Big, 50, 10, 16, 20);
      Assert (Count (Rects) = 1, "a caret is a single rectangle");
      Assert (Rects (1).X = 50 and then Rects (1).Width = 2 and then Rects (1).Height = 16,
              "the caret sits at its coordinates with the requested size");

      --  A zero clip window drops the caret.
      Rects.Clear;
      Draw_Caret (Rects, 0, 0, 50, 10, 16, 20);
      Assert (Count (Rects) = 0, "a zero clip window drops the caret");

      --  An off-screen caret is dropped.
      Rects.Clear;
      Draw_Caret (Rects, 40, 40, 50, 10, 16, 20);
      Assert (Count (Rects) = 0, "a caret past the clip width is dropped");

      --  Selected text's highlight spans the text.
      Rects.Clear;
      Draw_Text_Selection (Rects, Big, Big, 50, 10, 40, 16);
      Assert (Count (Rects) = 1 and then Rects (1).Width = 40 and then Rects (1).Color = Selection_Color,
              "selected text has one highlight in the selection colour");
   end Test_Caret;

   procedure Test_Marquee (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
   begin
      Draw_Marquee (Rects, Big, Big, 30, 30, 60, 40);
      Assert (Count (Rects) = 5, "a marquee is a translucent fill and a four-edge border");
      Assert (Rects (1).Color = Marquee_Color, "the first rectangle is the marquee fill");
      Assert (Rects (1).Width = 60 and then Rects (1).Height = 40, "the fill spans the marquee");

      Rects.Clear;
      Draw_Marquee (Rects, Big, Big, 30, 30, 0, 40);
      Assert (Count (Rects) = 0, "a zero-width marquee draws nothing");

      --  Cut_Below: what was drawn from the given positions on stops at
      --  the row; what was drawn before is left alone.
      declare
         Texts : Text_Command_Vectors.Vector;
         Icons : Icon_Command_Vectors.Vector;
      begin
         Rects.Clear;
         Rects.Append (Rectangle_Command'(X => 0, Y => 90, Width => 10, Height => 40, others => <>));
         Rects.Append (Rectangle_Command'(X => 0, Y => 90, Width => 10, Height => 40, others => <>));
         Rects.Append (Rectangle_Command'(X => 0, Y => 100, Width => 10, Height => 5, others => <>));
         Texts.Append (Text_Command'(X => 0, Y => 92, Width => 50, Height => 20, others => <>));
         Texts.Append (Text_Command'(X => 0, Y => 120, Width => 50, Height => 20, others => <>));
         Icons.Append (Icon_Command'(X => 0, Y => 92, Size => 16, others => <>));
         Cut_Below (Rects, Texts, Icons, First_Rectangle => 2, First_Text => 1, First_Icon => 1, Bottom => 100);
         Assert (Rects (1).Height = 40, "a rectangle drawn before is not cut");
         Assert (Count (Rects) = 2 and then Rects (2).Height = 10,
                 "one crossing the row is shortened to it, one at it is removed");
         Assert (Natural (Texts.Length) = 1 and then Texts (1).Clip_Bottom = 100,
                 "text above the row is marked to be cut there, text below it is removed");
         Assert (Icons (1).Clip_Bottom = 100, "and an icon is marked as text is");
      end;
   end Test_Marquee;

   procedure Test_Input_Field (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Rects : Rectangle_Command_Vectors.Vector;
   begin
      Draw_Input_Field (Rects, Big, Big, 10, 10, 120, 28);
      Assert (Count (Rects) = 5, "an input field is a fill and a four-edge border");
      Assert (Rects (1).Color = Input_Color, "the first rectangle is the field fill");
      Assert (Rects (1).Width = 120 and then Rects (1).Height = 28, "the fill spans the field");

      Rects.Clear;
      Draw_Input_Field (Rects, Big, Big, 10, 10, 0, 28);
      Assert (Count (Rects) = 0, "a zero-width input field draws nothing");
   end Test_Input_Field;

   procedure Test_Menu_Tree_Button_Scaling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package MT renames Guikit.Menu_Tree;

      --  Draw one footer button whose ten-character label overflows it, at a
      --  line height whose input-field padding (8 px at 20) is Padding: the
      --  label is shortened to stay one padding short of each edge.
      procedure Check (LH : Positive; Padding, Width : Natural) is
         Where   : constant String := " at line height" & LH'Image;
         Rects   : Rectangle_Command_Vectors.Vector;
         Text    : Text_Command_Vectors.Vector;
         Buttons : MT.Menu_Tree_Button_Vectors.Vector;
      begin
         Buttons.Append
           (MT.Menu_Tree_Button'
              (Label => U.To_Unbounded_String ("abcdefghij"), X => 10, Y => 10, Width => Width,
               Height => 2 * LH, others => <>));
         MT.Draw_Frame
           (Rectangles    => Rects,
            Text          => Text,
            Clip_Width    => Big,
            Clip_Height   => Big,
            Region_X      => 0,
            Region_Y      => 0,
            Region_Width  => 400,
            Region_Height => 400,
            Title         => U.Null_Unbounded_String,
            Config        => MT.Menu_Tree_Configuration'(Line_Height => LH, others => <>),
            Rows          => MT.Menu_Tree_Row_Vectors.Empty_Vector,
            Buttons       => Buttons,
            Draw_Chrome   => False);
         Assert (Count (Text) = 1, "the footer button draws its label" & Where);
         Assert (Text (1).Truncated and then Text (1).X >= 10 + Padding
                 and then Text (1).X + Text (1).Width <= 10 + Width - Padding,
                 "an over-wide button label is shortened to stay a scaled padding inside each edge" & Where);
      end Check;

      --  The panel's drop shadow (3 px in from the corner at 20 px) scales
      --  with the line height too.
      procedure Check_Shadow (LH : Positive; Offset : Natural) is
         Where : constant String := " at line height" & LH'Image;
         Rects : Rectangle_Command_Vectors.Vector;
         Text  : Text_Command_Vectors.Vector;
      begin
         MT.Draw_Frame
           (Rectangles    => Rects,
            Text          => Text,
            Clip_Width    => Big,
            Clip_Height   => Big,
            Region_X      => 0,
            Region_Y      => 0,
            Region_Width  => 400,
            Region_Height => 400,
            Title         => U.Null_Unbounded_String,
            Config        => MT.Menu_Tree_Configuration'(Line_Height => LH, others => <>),
            Rows          => MT.Menu_Tree_Row_Vectors.Empty_Vector,
            Buttons       => MT.Menu_Tree_Button_Vectors.Empty_Vector,
            Draw_Chrome   => True);
         Assert (Count (Rects) > 0, "the chrome is drawn" & Where);
         Assert (Rects (1).Color = Shadow_Color and then Rects (1).X = Offset and then Rects (1).Y = 400,
                 "the shadow starts the scaled offset in from the corner" & Where);
      end Check_Shadow;
   begin
      Check (20, Padding => 8, Width => 100);
      Check (30, Padding => 12, Width => 150);
      Check (40, Padding => 16, Width => 200);
      Check_Shadow (20, Offset => 3);
      Check_Shadow (40, Offset => 6);
   end Test_Menu_Tree_Button_Scaling;

   procedure Test_Toolbar_Elements (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      LH    : constant Positive := 20;
      Focus_Ring : constant Render_Color := Selection_Color;
      Area  : constant Guikit.Layout.Toolbar_Button_Area := Guikit.Layout.Toolbar_Button_Area_Of (0, 6, 32, 28, LH);
      Later : constant Guikit.Layout.Toolbar_Button_Area :=
        Guikit.Layout.Toolbar_Button_Area_Of (0, 6, 32, 28, LH, Group_Before => True);
      Rects : Rectangle_Command_Vectors.Vector;
      Text  : Text_Command_Vectors.Vector;

      function Drawn (Color : Render_Color) return Boolean is (for some Command of Rects => Command.Color = Color);
      function Wrote (Piece : String) return Boolean is
        (for some Command of Text => To_String (Command.Text) = Piece);

      procedure Button (Hovered, Pressed, On : Boolean) is
      begin
         Rects.Clear;
         Draw_Toolbar_Button (Rects, 500, 500, Area, Hovered => Hovered, Pressed => Pressed, On => On);
      end Button;

      procedure Field (Content : String; Focused : Boolean; Found : Boolean := True) is
      begin
         Rects.Clear;
         Text.Clear;
         Draw_Search_Field
           (Rects, Text, 500, 500, 100, 6, 200, 28,
            Text_X => 108, Text_Width => 120, Count_Width => 60, Content => Content, Cursor => Content'Length,
            Placeholder => "find", Count => "3/12", Line_Height => LH, Focused => Focused,
            Found => Found);
      end Field;
   begin
      Assert (Area.X > 0 and then Area.X + Area.Width < 32 and then Area.Y > 6 and then Area.Y + Area.Height <= 34,
              "the box lies inside the button");
      Assert (Area.Icon_X >= Area.X and then Area.Icon_X + Area.Icon_Size <= Area.X + Area.Width
              and then Area.Icon_Y >= Area.Y and then Area.Icon_Y + Area.Icon_Size <= Area.Y + Area.Height,
              "the glyph lies inside the box");
      Assert (Later.X > Area.X, "a group begins with a wider gap");
      Assert (Guikit.Layout.Toolbar_Button_Area_Of (5, 6, 0, 28, LH).Icon_Size = 0, "no room, no button");
      Button (Hovered => False, Pressed => False, On => False);
      Assert (Rects.Is_Empty, "an idle button has no box");
      Button (Hovered => True, Pressed => False, On => False);
      Assert (Rects.First_Element.Color = Hover_Color, "a box under the pointer");
      Button (Hovered => True, Pressed => False, On => True);
      Assert (Rects.First_Element.Color = Selection_Color, "one that is on shows it");
      Button (Hovered => True, Pressed => True, On => True);
      Assert (Rects.First_Element.Color = Pressed_Color, "a press shows over either");

      Field ("", Focused => False);
      Assert (Wrote ("find") and then not Wrote ("3/12"), "empty, the field says what it is for");
      Field ("abc", Focused => False);
      Assert (Wrote ("abc") and then Wrote ("3/12") and then not Drawn (Focus_Ring), "then the text and the count");
      Field ("abc", Focused => True);
      Assert (Drawn (Focus_Ring), "focused, it has the ring and the caret");
      Assert (not (for some Command of Text => Command.Color = Error_Text_Color), "with matches nothing is red");
      Field ("abc", Focused => True, Found => False);
      Assert (Wrote ("abc") and then (for all Command of Text => Command.Color = Error_Text_Color),
              "without any, what is typed and the count are");
      Field ("", Focused => True, Found => False);
      Assert (not (for some Command of Text => Command.Color = Error_Text_Color), "an empty field searches nothing");

      Rects.Clear;
      Text.Clear;
      Draw_Hover_Tooltip (Rects, Text, 500, 300, 490, 290, "one" & ASCII.LF & "second", LH);
      Assert (Wrote ("one") and then Wrote ("second"), "a tooltip has its rows");
      Assert (Rects.First_Element.X + Rects.First_Element.Width <= 490
              and then Rects.First_Element.Y + Rects.First_Element.Height <= 290,
              "without room after the pointer it goes before it");
      Rects.Clear;
      Draw_Hover_Tooltip (Rects, Text, 500, 300, 10, 10, "one", LH);
      Assert (Rects.First_Element.X > 10 and then Rects.First_Element.Y > 10, "else after it");
   end Test_Toolbar_Elements;

   procedure Test_Clipping_And_Fitting (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type U.Unbounded_String;
   begin
      Assert (Clipped_Size (10, 20, 100) = 20, "a run inside the limit keeps its size");
      Assert (Clipped_Size (90, 20, 100) = 10, "a run past the limit is cut at it");
      Assert (Clipped_Size (100, 20, 100) = 0, "a run starting at the limit is not drawn");
      Assert (Clipped_Size (10, 0, 100) = 0, "an empty run is not drawn");
      Assert
        (Clipped_Size (10, Natural'Last, 100) = 90
         and then Clipped_Size (Natural'Last - 1, Natural'Last, Natural'Last) = 1,
         "a huge run is clipped without overflowing");
      Assert (Fitted_Text (U.To_Unbounded_String ("abc"), 3) = U.To_Unbounded_String ("abc"), "text that fits stays");
      Assert
        (U.Length (Fitted_Text (U.To_Unbounded_String ("abcdef"), 3)) > 0
         and then Fitted_Text (U.To_Unbounded_String ("abcdef"), 3) /= U.To_Unbounded_String ("abcdef"),
         "text that does not fit is cut with an ellipsis");
   end Test_Clipping_And_Fitting;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Widgets_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Widgets;
