with Ada.Strings.Unbounded;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Draw;
with Guikit.Input;
with Guikit.Row_Form;
with Guikit.Text_Fields;

--  Exercises the form of rows: the keyboard's way round its controls, its
--  changes, that a press lands on what was drawn, and what it draws without
--  a GPU.
package body Guikit_Suite.Row_Form is

   use AUnit.Assertions;
   use Ada.Strings.Unbounded;
   package RF renames Guikit.Row_Form;
   use type RF.Change_Kind;
   use type Guikit.Draw.Accessibility_Role;

   type RF_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : RF_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out RF_Test_Case);

   procedure Test_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pointer (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_New_Rows_Keep_The_Caret (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Small_Panel (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Widths (T : in out AUnit.Test_Cases.Test_Case'Class);

   Line : constant := 20;
   Wide : constant := 700;

   function U (S : String) return Unbounded_String renames To_Unbounded_String;

   --  Count block rows of a box, a field and a button, and two buttons at
   --  the foot, the second off.
   function Rows_Of (Count : Positive; Typed : String := "abc") return RF.Row_Vectors.Vector is
   begin
      return Result : RF.Row_Vectors.Vector do
         for R in 1 .. Count loop
            declare
               Item : RF.Row;
               Id   : constant String := Integer'Image (R);
               Box  : RF.Cell := (Key => U ("box" & Id), Name => U ("Kind"), Kind => RF.Choice, Chosen => 1,
                                  others => <>);
            begin
               for Label of String'("xyz") loop
                  Box.Options.Append (U ("Option " & Label));
               end loop;
               Item.Cells.Append (RF.Cell'(Value => U (Id), Columns => 3, Look => RF.Muted, others => <>));
               Item.Cells.Append (Box);
               Item.Cells.Append
                 (RF.Cell'(Key => U ("text" & Id), Name => U ("Text"), Kind => RF.Entry_Field, Value => U (Typed),
                           others => <>));
               Item.Cells.Append
                 (RF.Cell'(Key => U ("drop" & Id), Kind => RF.Button, Value => U ("Remove"), others => <>));
               Result.Append (Item);
            end;
         end loop;
         declare
            Foot : RF.Row := (At_End => True, Line_Above => True, others => <>);
         begin
            Foot.Cells.Append (RF.Cell'(Key => U ("ok"), Kind => RF.Button, Value => U ("Apply"), others => <>));
            Foot.Cells.Append
              (RF.Cell'(Key => U ("off"), Kind => RF.Button, Value => U ("Off"), Enabled => False, others => <>));
            Result.Append (Foot);
         end;
      end return;
   end Rows_Of;

   Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
   Words : Guikit.Draw.Text_Command_Vectors.Vector;

   procedure Draw (F : in out RF.Form; Width : Natural := Wide; Height : Natural := 0) is
      Boxes : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Tall  : constant Natural := (if Height = 0 then RF.Natural_Height (F, Line) else Height);
   begin
      RF.Build_Frame
        (F, U ("Title"), U ("Close"), 10, 10, Width, Tall, Width + 20, Tall + 20, Line, True, -1, -1,
         Boxes, Words, Nodes);
      for Box of Boxes loop
         Assert (Box.X + Box.Width <= Width + 20 and then Box.Y + Box.Height <= Tall + 20, "a box is in the frame");
      end loop;
   end Draw;

   procedure Key (F : in out RF.Form; Code : Guikit.Input.Key_Code; Shift : Boolean := False) is
   begin
      Assert (RF.Handle_Key (F, Code, [Guikit.Input.Shift_Key => Shift, others => False]), "the form takes the key");
   end Key;

   procedure Test_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      F    : RF.Form;
      What : RF.Change;
   begin
      RF.Set_Rows (F, Rows_Of (2));
      Draw (F);
      Assert (RF.Focused_Key (F) = "box 1", "the first control has the keyboard");
      Key (F, Guikit.Input.Key_Tab);
      Assert (RF.Focused_Key (F) = "text 1" and then RF.In_Text (F), "Tab goes on to the field");
      Assert (not RF.Handle_Key (F, Guikit.Input.Key_Left, Guikit.Input.No_Modifiers),
              "the field's caret keys are the caller's");
      Key (F, Guikit.Input.Key_Down);
      Assert (RF.Focused_Key (F) = "text 2", "Down goes to the field below");
      Key (F, Guikit.Input.Key_Tab);
      Key (F, Guikit.Input.Key_Return);
      What := RF.Take_Change (F);
      Assert (What.Kind = RF.Pressed and then What.Key = "drop 2", "Enter presses a button");
      Assert (RF.Take_Change (F).Kind = RF.Nothing, "once");
      Key (F, Guikit.Input.Key_Tab);
      Key (F, Guikit.Input.Key_Tab);
      Assert (RF.Focused_Key (F) = "box 1", "past the end, and past what is off, to the start");
      Key (F, Guikit.Input.Key_Tab, Shift => True);
      Assert (RF.Focused_Key (F) = "ok", "and back");

      RF.Focus_On (F, "box 1");
      Key (F, Guikit.Input.Key_Return);
      Assert (RF.List_Is_Open (F), "Enter opens a box's list");
      Key (F, Guikit.Input.Key_Down);
      Key (F, Guikit.Input.Key_Return);
      What := RF.Take_Change (F);
      Assert (What.Kind = RF.Option_Chosen and then What.Option = 2 and then What.Key = "box 1",
              "the next option is chosen");
      Assert (not RF.List_Is_Open (F), "which closes the list");

      RF.Focus_On (F, "text 1");
      RF.Set_Text (F, "new");
      What := RF.Take_Change (F);
      Assert (What.Kind = RF.Text_Changed and then What.Text = "new", "a text is a change");
   end Test_Keyboard;

   procedure Test_Pointer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      F : RF.Form;

      --  Press the middle of the control a screen reader calls Name, the
      --  Nth of that name.
      function Press (Name : String; Nth : Positive := 1) return Boolean is
         Left : Natural := Nth;
      begin
         for Node of Nodes loop
            if Node.Name = Name and then Node.Role /= Guikit.Draw.Role_Dialog then
               Left := Left - 1;
               if Left = 0 then
                  return RF.Click (F, Node.X + Node.Width / 2, Node.Y + Node.Height / 2);
               end if;
            end if;
         end loop;
         Assert (False, Name & " is drawn");
         return False;
      end Press;
   begin
      RF.Set_Rows (F, Rows_Of (3));
      Draw (F);
      Assert (Press ("Remove", 2) and then RF.Take_Change (F).Key = "drop 2", "the second row's button");
      Assert (not Press ("Off"), "a button that is off does not answer");
      Assert (not RF.Click (F, 12, 12), "nor does the panel");
      Assert (Press ("Text", 3) and then RF.Focused_Key (F) = "text 3", "a field takes the keyboard");
      Draw (F);
      Assert (RF.Drawn_Text (F).Width > 0
              and then Guikit.Text_Fields.Cursor_At (RF.Drawn_Text (F), "abc", RF.Drawn_Text (F).X + 500) = 3,
              "and says where its text is");
      Assert (Press ("Kind", 1) and then RF.List_Is_Open (F), "a box opens its list");
      Draw (F);
      Assert (Press ("Option z") and then RF.Take_Change (F).Option = 3, "an option is chosen by a press");
      Assert (Press ("Kind", 1) and then RF.List_Is_Open (F), "opened again");
      Draw (F);
      Assert (RF.Click (F, 12, 12) and then not RF.List_Is_Open (F), "a press beside it closes the list");
      Assert (RF.Take_Change (F).Kind = RF.Nothing, "and chooses nothing");
   end Test_Pointer;

   procedure Test_New_Rows_Keep_The_Caret (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      F     : RF.Form;
      Field : Guikit.Text_Fields.Field_State;
   begin
      RF.Set_Rows (F, Rows_Of (2));
      RF.Focus_On (F, "text 2");
      Field := RF.Focused_Text (F);
      Guikit.Text_Fields.Place_Caret (Field, 1);
      RF.Select_Text (F, Field);
      RF.Set_Rows (F, Rows_Of (3));
      Assert (RF.Focused_Key (F) = "text 2" and then RF.Focused_Text (F).Cursor = 1, "the same text keeps its caret");
      RF.Set_Rows (F, Rows_Of (3, Typed => "other"));
      Assert (RF.Focused_Text (F).Cursor = 5, "another has it at the end");
      RF.Set_Rows (F, Rows_Of (1));
      Assert (RF.Focused_Key (F) = "box 1", "a control that went gives the keyboard to the first");
   end Test_New_Rows_Keep_The_Caret;

   procedure Test_Small_Panel (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      F     : RF.Form;
      Whole : Natural;

      function Shown (Text : String) return Boolean is (for some Item of Words => Item.Text = Text);
   begin
      RF.Set_Rows (F, Rows_Of (12));
      Whole := RF.Natural_Height (F, Line);
      Draw (F);
      Assert (Shown (" 1") and then Shown (" 12") and then Shown ("Apply"), "its own height shows every row");
      Draw (F, Height => Whole / 2);
      Assert (Shown (" 1") and then not Shown (" 12") and then Shown ("Apply"),
              "a low one shows the first, and the foot");
      RF.Focus_On (F, "text 12");
      Draw (F, Height => Whole / 2);
      Assert (Shown (" 12") and then not Shown (" 1") and then Shown ("Apply"), "the focus is scrolled to");
      RF.Scroll (F, -100);
      Draw (F, Height => Whole / 2);
      Assert (Shown (" 1"), "the wheel scrolls away from it");
      --  Its bar is somewhere at the right edge under the title.
      declare
         Taken : Boolean := False;
      begin
         for Top in 0 .. Whole / 2 loop
            RF.Press_Scrollbar (F, 10 + Wide - 3, Top, Taken);
            exit when Taken;
         end loop;
         Assert (Taken, "the bar takes a press");
         RF.Drag_Scrollbar (F, 5_000);
         Draw (F, Height => Whole / 2);
         Assert (Shown (" 12") and then not Shown (" 1"), "its thumb is dragged to the last row");
         RF.Drag_Scrollbar (F, -5_000);
         Draw (F, Height => Whole / 2);
         Assert (Shown (" 1"), "and back");
      end;
      --  Nothing leaves a panel too small for anything.
      for Width in 1 .. 12 loop
         Draw (F, Width => Width * 25, Height => Width * 12);
      end loop;
   end Test_Small_Panel;

   overriding function Name (T : RF_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Guikit.Row_Form");
   end Name;

   --  A box that fills its row stands as the field of another does, and a
   --  panel too low for a row over its foot scrolls the foot too.
   procedure Test_Widths (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      F    : RF.Form;
      Rows : RF.Row_Vectors.Vector := Rows_Of (2);

      function Named (Name : String) return Guikit.Draw.Accessibility_Node is
      begin
         for Node of Nodes loop
            if To_String (Node.Name) = Name then
               return Node;
            end if;
         end loop;
         return (others => <>);
      end Named;

      Low : constant Positive := RF.Height_For (2, 1, Line);
   begin
      for Width in 200 .. 700 loop
         Rows (2).Cells (3) :=
           (Key => U ("fill"), Name => U ("Fill"), Kind => RF.Choice, Options => Rows (1).Cells (2).Options,
            Chosen => 1, Fills => True, others => <>);
         RF.Set_Rows (F, Rows);
         Draw (F, Width);
         Assert (Named ("Fill").Width > 0 and then Named ("Fill").X = Named ("Text").X
                 and then Named ("Fill").Width = Named ("Text").Width,
                 "the box is under the field, as wide, in a panel of" & Width'Image);
      end loop;

      Draw (F, Height => Low);
      Assert (Named ("Apply").Width = 0, "the foot is below a panel that low");
      RF.Scroll (F, 10);
      Draw (F, Height => Low);
      Assert (Named ("Apply").Width > 0, "and is scrolled to");
   end Test_Widths;

   overriding procedure Register_Tests (T : in out RF_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Keyboard'Access, "the keyboard goes round the controls");
      Register_Routine (T, Test_Pointer'Access, "a press lands on what is drawn");
      Register_Routine (T, Test_New_Rows_Keep_The_Caret'Access, "new rows keep the keyboard and the caret");
      Register_Routine (T, Test_Small_Panel'Access, "a small panel scrolls its rows");
      Register_Routine (T, Test_Widths'Access, "a box fills its row, and a low panel scrolls its foot");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
   begin
      return Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite do
         Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new RF_Test_Case));
      end return;
   end Suite;

end Guikit_Suite.Row_Form;
