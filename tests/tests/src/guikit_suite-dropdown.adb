with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Draw;
with Guikit.Dropdown;
with Guikit.Input;

package body Guikit_Suite.Dropdown is

   use AUnit.Assertions;
   use Ada.Strings.Unbounded;
   package DD renames Guikit.Dropdown;
   use type DD.Outcome;
   use type Guikit.Draw.Accessibility_Role;

   type Dropdown_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Dropdown_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Dropdown_Test_Case);

   No_Mods  : Guikit.Input.Modifier_Set renames Guikit.Input.No_Modifiers;
   Alt_Only : constant Guikit.Input.Modifier_Set := [Guikit.Input.Alt_Key => True, others => False];

   LH : constant := 20;

   --  "Option 01" .. "Option <Count>".
   function Options (Count : Positive) return DD.Label_Vectors.Vector is
      Result : DD.Label_Vectors.Vector;
   begin
      for Index in 1 .. Count loop
         Result.Append
           (To_Unbounded_String
              ("Option " & (if Index < 10 then "0" else "")
               & Ada.Strings.Fixed.Trim (Index'Image, Ada.Strings.Left)));
      end loop;
      return Result;
   end Options;

   --  What one drawing of the list gave.
   type Frame is record
      Rectangles : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text       : Guikit.Draw.Text_Command_Vectors.Vector;
      Nodes      : Guikit.Draw.Accessibility_Node_Vectors.Vector;
   end record;

   --  Draw the list of a box 160 wide and 24 high at (X, Y) in a region of
   --  Width by Height, over a text command under the box and one at the top.
   procedure Draw
     (List    : in out DD.List_State;
      Labels  : DD.Label_Vectors.Vector;
      Current : Natural;
      Shown   : out Frame;
      X       : Natural := 200;
      Y       : Natural := 100;
      Width   : Natural := 400;
      Height  : Natural := 600;
      Hover_X : Integer := -1;
      Hover_Y : Integer := -1) is
   begin
      Shown := (others => <>);
      Shown.Text.Append
        (Guikit.Draw.Text_Command'
           (X => X, Y => Y + 30, Width => 50, Height => LH, Text => To_Unbounded_String ("under"), others => <>));
      Shown.Text.Append
        (Guikit.Draw.Text_Command'
           (X => 0, Y => 0, Width => 50, Height => LH, Text => To_Unbounded_String ("far"), others => <>));
      DD.Draw_List
        (List, Labels, Current, Shown.Rectangles, Shown.Text, Shown.Nodes, To_Unbounded_String ("Font"),
         X, Y, 160, 24, 0, 0, Width, Height, LH, Hover_X, Hover_Y);
   end Draw;

   function Shows (Shown : Frame; Label : String) return Boolean is
     (for some Command of Shown.Text => To_String (Command.Text) = Label);

   --  The node of an option in view, or of the list itself.
   function Node_Of (Shown : Frame; Label : String) return Guikit.Draw.Accessibility_Node is
   begin
      for Node of Shown.Nodes loop
         if To_String (Node.Name) = Label then
            return Node;
         end if;
      end loop;
      Assert (False, "nothing is shown of " & Label);
      return (others => <>);
   end Node_Of;

   procedure Test_Keys (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List   : DD.List_State;
      Labels : constant DD.Label_Vectors.Vector := Options (30);
      Shown  : Frame;

      procedure Press (Key : Guikit.Input.Key_Code; Lands_On : Positive; Message : String) is
      begin
         Assert (DD.Handle_Key (List, Key, No_Mods) = DD.Updated and then DD.Highlighted (List) = Lands_On,
                 Message & ", not on" & DD.Highlighted (List)'Image);
         Draw (List, Labels, 5, Shown);
         Assert (Node_Of (Shown, To_String (Labels (Lands_On))).Focused, Message & " in view");
      end Press;
   begin
      Assert (DD.Opens (Guikit.Input.Key_Return, No_Mods) and then DD.Opens (Guikit.Input.Key_Space, No_Mods)
              and then DD.Opens (Guikit.Input.Key_Down, Alt_Only)
              and then not DD.Opens (Guikit.Input.Key_Down, No_Mods)
              and then not DD.Opens (Guikit.Input.Key_Return, Alt_Only),
              "Enter, Space and Alt+Down open a list, and nothing else");
      Assert (DD.Handle_Key (List, Guikit.Input.Key_Down, No_Mods) = DD.Ignored, "a closed list takes no key");
      DD.Open (List, 0, 0);
      Assert (not DD.Is_Open (List), "a list of nothing does not open");
      DD.Open (List, 30, 5);
      Assert (DD.Is_Open (List) and then DD.Highlighted (List) = 5, "it opens on the chosen option");
      Draw (List, Labels, 5, Shown);
      Press (Guikit.Input.Key_Down, 6, "Down goes on by one");
      Press (Guikit.Input.Key_Up, 5, "Up goes back by one");
      Press (Guikit.Input.Key_End, 30, "End goes to the last");
      Press (Guikit.Input.Key_Down, 30, "Down stops at the last");
      Press (Guikit.Input.Key_Page_Up, 18, "Page Up goes back by the twelve in view");
      Press (Guikit.Input.Key_Page_Down, 30, "Page Down goes on by as many");
      Press (Guikit.Input.Key_Home, 1, "Home goes to the first");
      Press (Guikit.Input.Key_Up, 1, "Up stops at the first");
      Assert (DD.Handle_Key (List, Guikit.Input.Key_Right, No_Mods) = DD.Updated and then DD.Highlighted (List) = 1,
              "Right does nothing, and is not the caller's");
      Assert (DD.Handle_Key (List, Guikit.Input.Key_S, [Guikit.Input.Control_Key => True, others => False]) = DD.Ignored
              and then DD.Is_Open (List), "a chord is not the list's");
      Assert (DD.Handle_Key (List, Guikit.Input.Key_Escape, No_Mods) = DD.Dismissed and then not DD.Is_Open (List),
              "Escape closes it without a choice");
      DD.Open (List, 30, 5);
      Assert (DD.Handle_Key (List, Guikit.Input.Key_Return, No_Mods) = DD.Chosen and then not DD.Is_Open (List)
              and then DD.Highlighted (List) = 5, "Enter chooses the highlighted option");
      DD.Open (List, 30, 0);
      Assert (DD.Highlighted (List) = 1, "with nothing chosen it opens on the first");
      Assert (DD.Handle_Key (List, Guikit.Input.Key_Up, Alt_Only) = DD.Dismissed, "Alt+Up closes it");
   end Test_Keys;

   procedure Test_Typing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List   : DD.List_State;
      Labels : DD.Label_Vectors.Vector;
   begin
      Labels.Append (To_Unbounded_String ("Automatic"));
      Labels.Append (To_Unbounded_String ("Courier"));
      Labels.Append (To_Unbounded_String (Character'Val (16#C3#) & Character'Val (16#89#) & "cran"));
      Labels.Append (To_Unbounded_String ("cousine"));
      DD.Type_Text (List, Labels, "c");
      Assert (not DD.Is_Open (List), "typing opens nothing");
      DD.Open (List, 4, 1);
      DD.Type_Text (List, Labels, "c");
      Assert (DD.Highlighted (List) = 2, "a letter goes to the next option beginning with it");
      DD.Type_Text (List, Labels, "C");
      Assert (DD.Highlighted (List) = 4, "again to the one after, whatever the case");
      DD.Type_Text (List, Labels, "c");
      Assert (DD.Highlighted (List) = 2, "and round to the first");
      DD.Type_Text (List, Labels, "e");
      Assert (DD.Highlighted (List) = 3, "an accent does not hide a letter");
      DD.Type_Text (List, Labels, "x");
      Assert (DD.Highlighted (List) = 3, "a letter no option begins with changes nothing");
   end Test_Typing;

   procedure Test_Pointer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List   : DD.List_State;
      Labels : constant DD.Label_Vectors.Vector := Options (30);
      Shown  : Frame;
      Third  : Guikit.Draw.Accessibility_Node;
      Whole  : Guikit.Draw.Accessibility_Node;
   begin
      Assert (DD.Click (List, 210, 150) = DD.Ignored, "a closed list takes no click");
      DD.Open (List, 30, 1);
      Draw (List, Labels, 1, Shown);
      Third := Node_Of (Shown, "Option 03");
      Whole := Node_Of (Shown, "Font");
      Draw (List, Labels, 1, Shown, Hover_X => Third.X + 5, Hover_Y => Third.Y + 5);
      Assert (DD.Highlighted (List) = 3, "the pointer moved onto an option highlights it");
      Assert (DD.Handle_Key (List, Guikit.Input.Key_Down, No_Mods) = DD.Updated, "Down is the list's");
      Draw (List, Labels, 1, Shown, Hover_X => Third.X + 5, Hover_Y => Third.Y + 5);
      Assert (DD.Highlighted (List) = 4, "a resting pointer leaves the highlight to the keys");
      DD.Scroll (List, 3);
      Assert (DD.Scroll_Offset (List) = 3, "the wheel scrolls it");
      DD.Scroll (List, Integer'Last);
      Assert (DD.Scroll_Offset (List) = 18, "to its end and no further");
      Draw (List, Labels, 1, Shown, Hover_X => Third.X + 5, Hover_Y => Third.Y + 5);
      Assert (Shows (Shown, "Option 30") and then not Shows (Shown, "Option 18") and then DD.Highlighted (List) = 4,
              "the drawing keeps the scroll and the highlight");
      Assert (DD.Click (List, Whole.X + Whole.Width - 3, Whole.Y + 3) = DD.Updated and then DD.Is_Open (List)
              and then DD.Scroll_Offset (List) = 6, "a press on the bar above its thumb turns a page back");
      Draw (List, Labels, 1, Shown);
      Assert (DD.Click (List, Third.X + 5, Third.Y + 5) = DD.Chosen and then DD.Highlighted (List) = 9
              and then not DD.Is_Open (List), "a press chooses the option it lands on, scrolled as it is");
      DD.Open (List, 30, 1);
      Draw (List, Labels, 1, Shown);
      declare
         Taken : Boolean;
      begin
         DD.Press_Scrollbar (List, Whole.X + Whole.Width - 3, Whole.Y + 3, Taken);
         DD.Drag_Scrollbar (List, Whole.Y + 5_000);
         Assert (Taken and then DD.Is_Open (List) and then DD.Scroll_Offset (List) = 18, "its thumb is dragged");
      end;
      Assert (DD.Click (List, 10, 10) = DD.Dismissed and then not DD.Is_Open (List),
              "a press outside closes it without a choice");
   end Test_Pointer;

   procedure Test_Placement (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List  : DD.List_State;
      Shown : Frame;
      Box   : Guikit.Draw.Accessibility_Node;

      procedure Check_Inside (Width, Height : Natural; Message : String) is
      begin
         Assert (Box.X + Box.Width <= Width and then Box.Y + Box.Height <= Height,
                 Message & " stays inside the region");
         for Rectangle of Shown.Rectangles loop
            Assert (Rectangle.X + Rectangle.Width <= Width and then Rectangle.Y + Rectangle.Height <= Height,
                    Message & " draws nothing outside the region");
         end loop;
      end Check_Inside;
   begin
      DD.Open (List, 4, 2);
      Draw (List, Options (4), 2, Shown);
      Box := Node_Of (Shown, "Font");
      Assert (Box.Role = Guikit.Draw.Role_List and then Box.Y = 124 and then Box.X = 200 and then Box.Width = 160,
              "the list hangs below its box, as wide");
      Assert (Shows (Shown, "far") and then not Shows (Shown, "under"), "it drops the text it covers, and no other");
      Assert (Node_Of (Shown, "Option 02").Selected and then not Node_Of (Shown, "Option 01").Selected,
              "the chosen option is marked");
      Check_Inside (400, 600, "a list with room");

      DD.Open (List, 30, 1);
      Draw (List, Options (30), 1, Shown, Y => 560);
      Box := Node_Of (Shown, "Font");
      Assert (Box.Y + Box.Height = 560, "without room below it stands on its box");
      Check_Inside (400, 600, "a list opened upwards");

      DD.Open (List, 30, 30);
      Draw (List, Options (30), 30, Shown, Y => 60, Height => 200);
      Box := Node_Of (Shown, "Font");
      Check_Inside (400, 200, "a list in a low window");
      Assert (Shows (Shown, "Option 30") and then not Shows (Shown, "Option 01"),
              "one cut short shows the chosen option");

      DD.Open (List, 1, 1);
      declare
         Long : DD.Label_Vectors.Vector;
      begin
         Long.Append (To_Unbounded_String ([1 .. 100 => 'x']));
         Draw (List, Long, 1, Shown);
      end;
      Box := Node_Of (Shown, "Font");
      Assert (Box.X = 0 and then Box.Width = 400, "a list wider than its box grows to the region's edges");
      Check_Inside (400, 600, "a wide list");
      Assert (not Shows (Shown, [1 .. 100 => 'x']), "a label too long even so is shortened");

      DD.Open (List, 4, 1);
      Draw (List, Options (4), 1, Shown, Y => 0, Height => 10);
      Assert (not DD.Is_Open (List) and then Shown.Nodes.Is_Empty, "no room for one option closes it");
   end Test_Placement;

   procedure Test_Box (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Labels : constant DD.Label_Vectors.Vector := Options (3);
      Shown  : Frame;
      Width  : constant Natural := DD.Natural_Width (Labels, LH);
   begin
      DD.Draw_Box (Shown.Rectangles, Shown.Text, 400, 400, 10, 10, Width, 24, LH, Labels (1), False);
      Assert (Shows (Shown, "Option 01"), "a box of its natural width shows the option whole");
      Shown := (others => <>);
      DD.Draw_Box (Shown.Rectangles, Shown.Text, 400, 400, 10, 10, Width - 30, 24, LH, Labels (1), False);
      Assert (Natural (Shown.Text.Length) = 1 and then not Shows (Shown, "Option 01")
              and then Shown.Text.First_Element.Truncated, "a narrower one shortens it");
      Shown := (others => <>);
      DD.Draw_Box (Shown.Rectangles, Shown.Text, 400, 400, 10, 10, 6, 24, LH, Labels (1), True);
      Assert (Shown.Text.Is_Empty and then (for all R of Shown.Rectangles => R.X + R.Width <= 16),
              "one too narrow for its arrow draws neither it nor the option");
   end Test_Box;

   overriding function Name (T : Dropdown_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit dropdown");
   end Name;

   overriding procedure Register_Tests (T : in out Dropdown_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Keys'Access, "the keys open, move through, choose from and close a dropdown's list");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Typing'Access, "a typed letter goes to the next option beginning with it");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Pointer'Access, "the pointer highlights, scrolls, chooses from and closes a dropdown's list");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Placement'Access, "a dropdown's list opens where there is room and stays inside its region");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Box'Access, "a dropdown's box shows the chosen option, shortened to fit");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
      Item   : constant AUnit.Test_Cases.Test_Case_Access := new Dropdown_Test_Case;
   begin
      Result.Add_Test (Item);
      return Result;
   end Suite;

end Guikit_Suite.Dropdown;
