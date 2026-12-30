with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Layout;
with Guikit.Browser_Controls;
with Guikit.Tab_Strips;
with Guikit.Draw;
with Guikit.Text_Fields;

--  Geometry tests for Guikit.Layout. Every calculator is exercised with known
--  inputs and asserted against hand-computed geometry, plus the saturating and
--  hit-test helpers and the monotonic/edge behavior of the toolbar layout.
package body Guikit_Suite.Layout is

   use AUnit.Assertions;
   use Guikit.Layout;

   type Layout_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Layout_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Layout_Test_Case);

   procedure Test_Browser (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Guikit.Browser_Controls;
      use Guikit.Tab_Strips;
      W : Sizes := [50, 180, 260];
      V : Guikit.Draw.Triangle_Command_Vectors.Vector;
      S : constant String := "a" & Character'Val (195) & Character'Val (169) & "z";
   begin
      Fit (250, W);
      Assert (W = [50, 100, 100] and then Visible_Count (10, 4) = 1, "limited tab strip");
      Fit (0, W);
      Assert (W = [0, 0, 0], "no space");
      Assert (Step (S, 1, True) = 3 and then Step (S, 3, False) = 1, "UTF-8 boundaries");
      Assert (Viewport (S, 3, 2) = S (2 .. 3) & "|", "caret window");
      Assert (Filter_Width (360, False) = 0 and then Filter_Width (360, True) > 0, "compact filter");
      Assert (Fraction (-1, 0, 100) = 0.0 and then Fraction (99, 0, 100) = 1.0, "slider endpoints");
      Star (V, 10.0, 10.0, True);
      Assert (not V.Is_Empty, "star geometry");
   end Test_Browser;

   procedure Test_Within (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Saturating (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Scaled (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Caret_And_Label (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Toolbar_Layout (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Toolbar_Buttons (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Scope_Chip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bottom_Bar (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Settings_Action_Buttons (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Settings_Entry_Buttons (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Settings_Pane (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Scroll_Offset_For_Selection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Scrollbar_Thumb (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Visible_Row_Count (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Text_Field_View (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Layout_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit layout geometry");
   end Name;

   overriding procedure Register_Tests (T : in out Layout_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Browser'Access, "Browser controls and tab geometry");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Within'Access, "Within and Within_Rect test point containment");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Saturating'Access, "Saturating_Multiply and Saturating_Add clamp at Natural'Last");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Scaled'Access,
         "Scaled grows chrome with the line height, rounds down, never shrinks and saturates");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Caret_And_Label'Access, "Caret_Advance_Width and Label_Pixel_Width measure as expected");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Toolbar_Layout'Access, "Calculate_Toolbar_Layout splits a window into three sections");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Toolbar_Buttons'Access, "toolbar left-button X and width tile the left section");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Scope_Chip'Access, "the filter scope chip fits or hides with the filter field width");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Bottom_Bar'Access, "Calculate_Bottom_Bar_Layout partitions the bottom bar");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Settings_Action_Buttons'Access, "Calculate_Settings_Action_Button_Layout halves the text column");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Settings_Entry_Buttons'Access, "Calculate_Settings_Entry_Button_Layout right-aligns two buttons");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Settings_Pane'Access, "Calculate_Settings_Pane_Layout centers the settings pane");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Scroll_Offset_For_Selection'Access,
         "Scroll_Offset_For_Selection keeps the selection within the visible window");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Scrollbar_Thumb'Access,
         "Calculate_Scrollbar_Thumb sizes and positions the thumb proportionally");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Visible_Row_Count'Access, "Visible_Row_Count counts whole rows and is zero-safe");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Text_Field_View'Access, "a field scrolls a long value so its caret stays inside");
   end Register_Tests;

   procedure Test_Within (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Within (5, 0, 10), "a coordinate inside the span is contained");
      Assert (Within (0, 0, 10), "the left edge is contained");
      Assert (not Within (10, 0, 10), "the right edge is exclusive");
      Assert (not Within (5, 0, 0), "a zero-width span contains nothing");
      Assert (not Within (2, 5, 10), "a coordinate left of the span is not contained");

      Assert (Within_Rect (5, 5, 0, 0, 10, 10), "a point inside the rectangle is contained");
      Assert (not Within_Rect (5, 10, 0, 0, 10, 10), "the bottom edge is exclusive");
      Assert (not Within_Rect (5, 5, 0, 0, 10, 0), "a zero-height rectangle contains nothing");
   end Test_Within;

   procedure Test_Saturating (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Saturating_Multiply (3, 4) = 12, "3 * 4 is 12");
      Assert (Saturating_Multiply (5, 0) = 0, "any value times zero is zero");
      Assert (Saturating_Multiply (Natural'Last, 2) = Natural'Last, "multiplication saturates at Natural'Last");
      Assert (Saturating_Add (3, 4) = 7, "3 + 4 is 7");
      Assert (Saturating_Add (Natural'Last, 1) = Natural'Last, "addition saturates at Natural'Last");
   end Test_Saturating;

   procedure Test_Scaled (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  At the reference line height every base is unchanged.
      Assert (Scaled (8, 20) = 8, "at the reference line height a base is unchanged");
      Assert (Scaled (5, 20) = 5, "at the reference line height an odd base is unchanged");
      Assert (Scaled (0, 40) = 0, "a zero base stays zero at any line height");

      --  1.5x: Base * 30 / 20, truncated toward zero.
      Assert (Scaled (8, 30) = 12, "an even base grows by half at 1.5x");
      Assert (Scaled (14, 30) = 21, "the settings padding grows by half at 1.5x");
      Assert (Scaled (5, 30) = 7, "an odd base at 1.5x rounds down (7.5 is 7)");
      Assert (Scaled (7, 30) = 10, "an odd base at 1.5x rounds down (10.5 is 10)");
      Assert (Scaled (1, 30) = 1, "a one-pixel base at 1.5x rounds down to one");
      Assert (Scaled (8, 21) = 8, "a line height just past the reference rounds a small base down (8.4 is 8)");
      Assert (Scaled (20, 21) = 21, "a base equal to the reference grows one-for-one with the line height");

      --  2x: exactly double, odd or even.
      Assert (Scaled (8, 40) = 16, "an even base doubles at 2x");
      Assert (Scaled (5, 40) = 10, "an odd base doubles exactly at 2x");
      Assert (Scaled (216, 40) = 432, "a large base doubles at 2x");

      --  Below the reference the base is kept, never shrunk.
      Assert (Scaled (8, 10) = 8, "a line height below the reference keeps the base");
      Assert (Scaled (14, 19) = 14, "a line height just below the reference keeps the base");
      Assert (Scaled (14, 1) = 14, "a one-pixel line height keeps the base");

      --  Extremes saturate at Natural'Last rather than raising Constraint_Error.
      Assert (Scaled (Natural'Last, 20) = Natural'Last, "the largest base is unchanged at the reference");
      Assert (Scaled (Natural'Last, 10) = Natural'Last, "the largest base is unchanged below the reference");
      Assert (Scaled (Natural'Last, 40) = Natural'Last, "the largest base saturates at 2x");
      Assert (Scaled (Natural'Last / 2 + 1, 40) = Natural'Last, "a base just past half the range saturates at 2x");
      Assert (Scaled (Natural'Last / 2, 40) = Natural'Last - 1, "a base of half the range doubles without saturating");
      Assert (Scaled (Natural'Last, Positive'Last) = Natural'Last,
              "the largest base at the largest line height saturates");
      Assert (Scaled (1, Positive'Last) = Positive'Last / 20,
              "a unit base at the largest line height is that height over 20, rounded down");
      Assert (Scaled (8, Positive'Last) = 858_993_458,
              "a padding at the largest line height scales in 64 bits without overflow");
      Assert (Scaled (20, Positive'Last) = Natural'Last, "a reference-sized base reaches exactly Natural'Last");
      Assert (Scaled (100, Positive'Last) = Natural'Last, "a large padding at the largest line height saturates");
   end Test_Scaled;

   procedure Test_Caret_And_Label (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Caret_Advance_Width (20) = 10, "a 20px line height yields a 10px caret advance: half of it");
      --  An application's own grid: 10 wide for every 18 of line height.
      Set_Cell_Shape (10, 18);
      Assert (Caret_Advance_Width (18) = 10 and then Caret_Advance_Width (36) = 20,
              "a set cell shape gives the application's own advance");
      --  An extreme line height saturates rather than overflowing.
      Assert (Caret_Advance_Width (Positive'Last) = Positive'Last / 18, "an extreme line height does not overflow");
      Set_Cell_Shape (1, 2);
      Assert (Caret_Advance_Width (20) = 10, "and the default shape is half the line height again");
      Assert (Caret_Advance_Width (1) = 1, "the caret advance is never zero");
      Assert (Caret_Advance_Width (40) >= Caret_Advance_Width (20),
              "caret advance is monotonic in line height");
      Assert (Label_Pixel_Width ("abc", 10) = 30, "three cells at 10px each measure 30px");
      Assert (Label_Pixel_Width ("", 10) = 0, "an empty label measures zero pixels");
   end Test_Caret_And_Label;

   procedure Test_Toolbar_Layout (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Wide   : constant Toolbar_Layout := Calculate_Toolbar_Layout (1000);
      Narrow : constant Toolbar_Layout := Calculate_Toolbar_Layout (100);
   begin
      Assert (Wide.Left_X = 0, "the left section starts at the origin");
      Assert (Wide.Left_Width = 256, "the left section fits all eight 32px buttons");
      Assert (Wide.Right_Width = 250, "the right section is a quarter of the window");
      Assert (Wide.Right_X = 750, "the right section is right-aligned");
      Assert (Wide.Middle_X = 256, "the middle section follows the left section");
      Assert (Wide.Middle_Width = 494, "the middle section fills the remaining width");
      Assert
        (Wide.Left_Width + Wide.Middle_Width + Wide.Right_Width = 1000,
         "the three sections span the whole window");

      Assert (Narrow.Left_Width = 0, "a narrow window drops the fixed left section");
      Assert
        (Narrow.Left_Width + Narrow.Middle_Width + Narrow.Right_Width = 100,
         "the sections still span a narrow window");
   end Test_Toolbar_Layout;

   procedure Test_Toolbar_Buttons (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Toolbar : constant Toolbar_Layout := Calculate_Toolbar_Layout (1000);
   begin
      Assert (Toolbar_Left_Button_X (Toolbar, 0) = 0, "the first button starts at the left edge");
      Assert (Toolbar_Left_Button_X (Toolbar, 3) = 96, "the fourth button starts at 3 * 32px");
      Assert (Toolbar_Left_Button_Width (Toolbar, 0) = 32, "each button in a full toolbar is 32px wide");
      Assert (Toolbar_Left_Button_Width (Toolbar, 8) = 0, "a button beyond the count has no width");
   end Test_Toolbar_Buttons;

   procedure Test_Scope_Chip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Wide_Toolbar : constant Toolbar_Layout :=
        (Right_X => 800, Right_Width => 200, others => 0);
      Narrow_Toolbar : constant Toolbar_Layout :=
        (Right_X => 900, Right_Width => 100, others => 0);
      Chip_W : constant Natural := 90;  --  caller-measured label width
      Chip : constant Scope_Chip_Region := Filter_Scope_Chip_Region_Of (Wide_Toolbar, Chip_W, 20);
   begin
      Assert (Chip.Visible, "a wide filter section shows the scope chip");
      Assert (Chip.Width = 94, "the chip is as wide as the filter field beside it");
      Assert (Filter_Scope_Chip_Region_Of (Wide_Toolbar, 120, 20).Width = 120,
              "a chip whose label needs more than half keeps its label's width");
      Assert (Chip.Height = 28, "the chip is one input-field tall");
      Assert (Chip.Y = 6, "the chip is vertically centered in the toolbar");
      Assert (Chip.X = 900, "the chip is right-aligned inside the filter section");
      Assert (Filter_Input_Field_Width (Wide_Toolbar, Chip_W, 20) = 94,
              "the filter field is narrowed to end one margin before the chip");
      --  The path field ends one margin before the filter section, so the
      --  filter field is as far from it as from the chip.
      Assert (Filter_Input_Field_X (Wide_Toolbar) = 800, "the filter field starts at its section's edge");
      Assert (Chip.X - (Filter_Input_Field_X (Wide_Toolbar) + Filter_Input_Field_Width (Wide_Toolbar, Chip_W, 20))
              = Toolbar_Field_Margin (20),
              "one margin to the chip, as from the path field, which ends one margin before the section");

      Assert (not Filter_Scope_Chip_Region_Of (Narrow_Toolbar, Chip_W, 20).Visible,
              "a narrow filter section hides the scope chip");
      Assert (Filter_Input_Field_Width (Narrow_Toolbar, Chip_W, 20) = 94,
              "with no chip the filter field spans the section less the margin at the window's edge");
      Assert (not Filter_Scope_Chip_Region_Of (Wide_Toolbar, 0, 20).Visible,
              "a zero-width chip is not shown");
   end Test_Scope_Chip;

   procedure Test_Bottom_Bar (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Bar : constant Bottom_Bar_Layout :=
        Calculate_Bottom_Bar_Layout
          (Width               => 800,
           Small_Label_Width   => 30,
           Large_Label_Width   => 30,
           Details_Label_Width => 30,
           Sort_Label_Width    => 30,
           Info_Label_Width    => 30,
           Line_Height         => 20);
   begin
      Assert (Bar.View_Mode_X = 0, "the view-mode section is flush against the left window edge");
      Assert (Bar.View_Mode_Width = 126, "the view-mode section holds the three 42px buttons");
      --  The section is split into cells by Guikit.Segmented, not by per-button
      --  layout fields; only the section origin and width live in the layout.
      Assert (Bar.Sort_Button_Width = 46, "the sort button uses the input-field padding");
      Assert (Bar.Sort_Button_X = 126, "the sort button follows the view-mode section");
      --  The info-pane toggle hugs its label (two paddings), here floored at the
      --  button minimum since the 30px label is short.
      Assert (Bar.Info_Pane_Width = 40, "the info-pane toggle is no wider than its label needs");
      Assert (Bar.Info_Pane_X + Bar.Info_Pane_Width = 800,
              "the info-pane toggle is flush against the right window edge");
      Assert (Bar.Info_Pane_X = 760, "the info pane toggle is right-aligned to the window edge");

      --  A longer info label is sized to label + two paddings, not the wider
      --  three-padding button spacing (which would give 60).
      declare
         Wide : constant Bottom_Bar_Layout :=
           Calculate_Bottom_Bar_Layout
             (Width               => 800,
              Small_Label_Width   => 30,
              Large_Label_Width   => 30,
              Details_Label_Width => 30,
              Sort_Label_Width    => 30,
              Info_Label_Width    => 48,
              Line_Height         => 20);
      begin
         Assert (Wide.Info_Pane_Width = 56, "the info-pane toggle is label + two paddings, not more");
      end;
   end Test_Bottom_Bar;

   procedure Test_Settings_Action_Buttons (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Buttons : constant Settings_Action_Button_Layout :=
        Calculate_Settings_Action_Button_Layout (Text_X => 10, Text_Width => 100);
   begin
      Assert (Buttons.First_Button_X = 10, "the first action button starts at the text column");
      Assert (Buttons.First_Button_Width = 48, "the first action button is half the column less the gap");
      Assert (Buttons.Second_Button_X = 62, "the second action button follows the gap");
      Assert (Buttons.Second_Button_Width = 48, "the second action button fills the rest of the column");
      Assert (Buttons.Total_Width = 100, "the two buttons and the gap span the column");
   end Test_Settings_Action_Buttons;

   procedure Test_Settings_Entry_Buttons (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Buttons : constant Settings_Entry_Button_Layout :=
        Calculate_Settings_Entry_Button_Layout
          (Pane_X             => 0,
           Pane_Width         => 500,
           Add_Label_Width    => 30,
           Remove_Label_Width => 30);
   begin
      Assert (Buttons.Add_Button_Width = 46, "the add button is label + input padding wide");
      Assert (Buttons.Remove_Button_Width = 46, "the remove button matches");
      Assert (Buttons.Total_Width = 96, "both buttons and the gap span 96px");
      Assert (Buttons.Add_Button_X = 390, "the buttons are right-aligned in the pane");
      Assert (Buttons.Remove_Button_X = 440, "the remove button follows the add button and gap");
   end Test_Settings_Entry_Buttons;

   procedure Test_Settings_Pane (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Pane : constant Settings_Pane_Layout :=
        Calculate_Settings_Pane_Layout
          (Width          => 1000,
           Height         => 800,
           Toolbar_Height => 40,
           Line_Height    => 20);
   begin
      Assert (Pane.Width = 800, "the pane is four fifths of a wide window");
      Assert (Pane.X = 100, "the pane is horizontally centered");
      Assert (Pane.Y = 133, "the pane starts below a proportional top margin");
      Assert (Pane.Height = 440, "the pane is tall enough for a section's content rows");
      Assert (Pane.Text_X = 114, "the inner text column is inset by the pane padding");
      Assert (Pane.Text_Y = 147, "the inner text top is inset by the pane padding");
      Assert (Pane.Text_Width = 772, "the inner text column spans the pane less both paddings");
   end Test_Settings_Pane;

   procedure Test_Scroll_Offset_For_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      function Offset_For (Selected, Count, Visible, Current : Natural) return Natural
        renames Scroll_Offset_For_Selection;
   begin
      Assert (Offset_For (0, 0, 4, 0) = 0, "no results yields offset zero");
      Assert (Offset_For (0, 10, 4, 3) = 0, "no selection yields offset zero");
      Assert (Offset_For (3, 3, 4, 2) = 0, "when all results fit, the offset is zero");
      Assert (Offset_For (5, 20, 4, 3) = 3,
              "a selection already inside the window leaves the offset unchanged");
      Assert (Offset_For (2, 20, 4, 5) = 1,
              "a selection above the window scrolls up so it is the first row");
      Assert (Offset_For (10, 20, 4, 2) = 6,
              "a selection below the window scrolls down so it is the last row");
      Assert (Offset_For (20, 20, 4, 100) = 16,
              "an over-large offset is clamped to the last full page");
   end Test_Scroll_Offset_For_Selection;

   procedure Test_Scrollbar_Thumb (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         Fits : constant Scrollbar_Thumb :=
           Calculate_Scrollbar_Thumb (100, 100, 100, 0, 0, 10);
      begin
         Assert (Fits.Length = 0 and then Fits.Offset = 0,
                 "content that fits the track yields no thumb");
      end;

      declare
         Top : constant Scrollbar_Thumb :=
           Calculate_Scrollbar_Thumb (100, 50, 200, 0, 150, 10);
      begin
         Assert (Top.Length = 25, "the thumb length is proportional to the visible fraction");
         Assert (Top.Offset = 0, "at scroll zero the thumb sits at the track top");
      end;

      declare
         Bottom : constant Scrollbar_Thumb :=
           Calculate_Scrollbar_Thumb (100, 50, 200, 150, 150, 10);
      begin
         Assert (Bottom.Length = 25, "scrolling does not change the thumb length");
         Assert (Bottom.Offset = 75, "at max scroll the thumb sits at the track end (100 - 25)");
      end;

      declare
         Tiny : constant Scrollbar_Thumb :=
           Calculate_Scrollbar_Thumb (100, 1, 1000, 0, 0, 12);
      begin
         Assert (Tiny.Length = 12, "a tiny visible fraction clamps to the minimum thumb length");
      end;
   end Test_Scrollbar_Thumb;

   procedure Test_Visible_Row_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Visible_Row_Count (100, 20) = 5, "five whole rows fit in the height");
      Assert (Visible_Row_Count (105, 20) = 5, "a partial trailing row is not counted");
      Assert (Visible_Row_Count (0, 20) = 0, "zero height yields zero rows");
      Assert (Visible_Row_Count (100, 0) = 0, "zero row height yields zero rows");
   end Test_Visible_Row_Count;

   procedure Test_Text_Field_View (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Line height 24: a cell is 12 pixels, so 360 pixels hold 30 columns.
      Long  : constant String := [1 .. 50 => 'x'];
      At_End : constant Guikit.Text_Fields.View := Guikit.Text_Fields.View_Of (Long, 50, 360, 24, 2);
      Short : constant Guikit.Text_Fields.View := Guikit.Text_Fields.View_Of ("abc", 1, 360, 24, 2);
   begin
      Assert (At_End.Skip_Bytes = 21, "the first 21 columns scroll off:" & At_End.Skip_Bytes'Image);
      Assert (At_End.Caret_X <= 358, "the caret stays inside the field:" & At_End.Caret_X'Image);
      Assert (Short.Skip_Bytes = 0 and then Short.Caret_X = 12, "a short value does not scroll");
   end Test_Text_Field_View;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Layout_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Layout;
