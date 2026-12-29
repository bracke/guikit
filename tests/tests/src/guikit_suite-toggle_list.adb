with Ada.Strings.Unbounded;
with AUnit.Assertions;
with AUnit.Test_Cases;
with Guikit.Draw;
with Guikit.Input;
with Guikit.Toggle_List;
with Guikit.Utf8;

package body Guikit_Suite.Toggle_List is

   use AUnit.Assertions;
   use Guikit.Draw;
   use Guikit.Toggle_List;
   use type Ada.Strings.Unbounded.Unbounded_String;

   type Toggle_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Toggle_Test) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Toggle_Test);

   Calls : Natural;
   Last  : Selection (1 .. 4);

   procedure Record_Change (Values : Selection) is
   begin
      Calls := Calls + 1;
      Last := Values;
   end Record_Change;

   procedure Test_Changes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List : List_State := Create (On_Change => Record_Change'Access);
      R    : Rectangle_Command_Vectors.Vector;
      A    : Accessibility_Node_Vectors.Vector;
   begin
      Calls := 0;
      Assert (Status (List) = [1 .. 4 => False], "four unchecked by default");
      Assert (Click (List, 0, 0) = 0, "no click before drawing");
      Set_Status (List, [True, False, False, True]);
      Set_Status (List, Status (List));
      Assert (Calls = 1 and then Last = [True, False, False, True], "one notification for a bulk change");
      begin
         Set_Status (List, [True]);
         Assert (False, "wrong length accepted");
      exception
         when Constraint_Error => null;
      end;
      Assert (Status (List) = Last and then Calls = 1, "wrong length leaves selection intact");
      Build_Frame (List, 10, 5, 100, 50, R, A, Label => "Day");
      Assert (A.Last_Index = 4 and then Natural_Width (List) = 73, "four boxes and three narrow gaps");
      for I in 1 .. 4 loop
         Assert (A (I).Role = Role_Check_Box and then A (I).Selected = Last (I)
                 and then A (I).Name = "Day" & I'Image and then A (I).X = 10 + (I - 1) * 19
                 and then A (I).Y = 5, "accessible box matches selection and position");
      end loop;
      Assert (Click (List, 26, 5) = 0 and then Click (List, 29, 21) = 0
              and then Click (List, -1, 5) = 0 and then Click (List, 83, 5) = 0, "misses");
      Assert (Calls = 1, "no notification on misses");
      Assert (Click (List, 29, 5) = 2, "second box top left");
      Assert (Calls = 2 and then Last = [True, True, False, True] and then Last = Status (List), "second checked");
      Assert (Click (List, 44, 20) = 2, "second box bottom right");
      Assert (Calls = 3 and then Last = [True, False, False, True], "second unchecked");
   end Test_Changes;

   procedure Test_Clipping (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List : List_State := Create (3);
      R    : Rectangle_Command_Vectors.Vector;
      A    : Accessibility_Node_Vectors.Vector;
   begin
      Set_Status (List, [False, True, False]);
      Build_Frame (List, 0, 0, 55, 17, R, A, Line_Height => 40);
      Assert (Natural_Width (List, 40) = 108 and then A.Last_Index = 2, "scaled row with last box hidden");
      Assert (A (2).X = 38 and then A (2).Width = 17 and then A (2).Height = 17, "partial box");
      Assert (not R.Is_Empty, "boxes drawn");
      for Box of R loop
         Assert (Box.X + Box.Width <= 55 and then Box.Y + Box.Height <= 17, "drawing clipped");
      end loop;
      Assert (Click (List, 55, 16) = 0 and then Click (List, 54, 17) = 0, "invisible pixels ignored");
      Assert (Click (List, 54, 16) = 2, "visible corner toggles");
      Assert (Status (List) = [False, False, False], "custom count without handler");
   end Test_Clipping;

   procedure Test_Keyboard (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Guikit.Input;
      List : List_State := Create (On_Change => Record_Change'Access);
   begin
      Calls := 0;
      Assert (not Handle_Key (List, Key_Space), "no keyboard input without focus");
      Set_Enabled (List, 2, False);
      Set_Focus (List, True);
      Assert (Focused_Index (List) = 1, "focus starts at first enabled box");
      Assert (Handle_Key (List, Key_Right) and then Focused_Index (List) = 3, "skip disabled");
      Assert (not Handle_Key (List, Key_Space, [Control_Key => True, others => False]), "leave shortcuts alone");
      Assert (Handle_Key (List, Key_Space) and then Get_Checked (List, 3), "space checks focused item");
      Set_Checked (List, 3, True);
      Assert (Calls = 1 and then Last = Status (List), "no duplicate notification");
      Assert (Handle_Key (List, Key_End) and then Focused_Index (List) = 4, "end");
      Set_Enabled (List, 4, False);
      Assert (Focused_Index (List) = 3, "focus moves back when last box disabled");
      Assert (Handle_Key (List, Key_Left) and then Focused_Index (List) = 1, "skip backward");
      Set_Enabled (List, 1, False);
      Assert (Focused_Index (List) = 3, "focus moves forward");
      Set_Enabled (List, False);
      Assert (Focused_Index (List) = 0 and then not Handle_Key (List, Key_Space), "disabled row");
      Set_Checked (List, 2, True);
      Assert (Get_Checked (List, 2) and then Calls = 2, "app can change disabled boxes");
      Set_Enabled (List, True);
      Set_Focus (List, True);
      Assert (Focused_Index (List) = 3, "individual settings survive");
      Set_Enabled (List, 3, False);
      Assert (Focused_Index (List) = 0, "no enabled items");
   end Test_Keyboard;

   procedure Test_Labels (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List : List_State := Create (2, Box_Size => 24, Spacing => 6);
      R : Rectangle_Command_Vectors.Vector;
      A : Accessibility_Node_Vectors.Vector;
      Text : aliased Text_Command_Vectors.Vector;
      Tips : aliased Tooltip_Command_Vectors.Vector;
   begin
      Set_Label (List, 1, "ABC", "A hint");
      Set_Enabled (List, 2, False);
      Build_Frame (List, 0, 0, 120, 40, R, A, Hover_X => 52, Hover_Y => 10,
                   Text => Text'Access, Tooltips => Tips'Access);
      Assert (Natural_Width (List) = 88 and then A (2).X = 64, "caption and custom gap measured");
      Assert (R.First_Element.Color = Hover_Color and then R.First_Element.Width = 24, "caption hover");
      Assert (Text.Last_Index = 1 and then Text (1).Text = "ABC" and then Text (1).X = 28, "visible caption");
      Assert (Tips.Last_Index = 1 and then Tips (1).Text = "A hint" and then Tips (1).Width = 58, "tooltip");
      Assert (A (1).Name = "ABC" and then A (1).Description = "A hint" and then not A (2).Enabled, "node state");
      Assert (Click (List, 58, 1) = 0 and then Click (List, 64, 1) = 0, "gap and disabled box ignored");
      Assert (Click (List, 57, 1) = 1 and then Focused_Index (List) = 1, "caption click focuses");
      A.Clear;
      R.Clear;
      Build_Frame (List, 0, 0, 120, 40, R, A);
      Assert (A (1).Focused and then A (1).Selected, "focus and selection exposed");
      Set_Enabled (List, False);
      Assert (Click (List, 1, 1) = 0 and then Get_Checked (List, 1), "disabled list ignores clicks");
   end Test_Labels;

   procedure Test_Visible_Focus (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Guikit.Input;
      List : List_State := Create;
      R : Rectangle_Command_Vectors.Vector;
      A : Accessibility_Node_Vectors.Vector;
   begin
      Set_Focus (List, True);
      Build_Frame (List, 0, 0, 80, 20, R, A);
      Assert (Handle_Key (List, Key_End) and then Focused_Index (List) = 4, "full row");
      Set_Enabled (List, 3, False);
      A.Clear;
      Build_Frame (List, 0, 0, 45, 20, R, A);
      Assert (Focused_Index (List) = 2 and then A (2).Focused, "resize skips disabled partial box");
      Assert (Handle_Key (List, Key_Right) and then Focused_Index (List) = 2, "cannot move past clip");
      Assert (Handle_Key (List, Key_End) and then Focused_Index (List) = 2, "end respects clip");
      Assert (Handle_Key (List, Key_Space) and then Status (List) = [False, True, False, False], "visible toggle");
      Set_Enabled (List, 1, False);
      Set_Enabled (List, 2, False);
      Set_Focus (List, True);
      Assert (Focused_Index (List) = 0 and then not Handle_Key (List, Key_Space), "only hidden box enabled");
      Build_Frame (List, 0, 0, 80, 20, R, A);
      Set_Focus (List, True);
      Assert (Focused_Index (List) = 4, "restored width");
      Build_Frame (List, 0, 0, 80, 0, R, A);
      Assert (Focused_Index (List) = 0 and then Click (List, 60, 1) = 0, "hidden row loses focus and targets");
   end Test_Visible_Focus;

   procedure Test_Small_Captions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List : List_State := Create (1, Box_Size => 8);
      R : Rectangle_Command_Vectors.Vector;
      A : Accessibility_Node_Vectors.Vector;
      Text : aliased Text_Command_Vectors.Vector;
      Tips : aliased Tooltip_Command_Vectors.Vector;
      Caption : constant String := Guikit.Utf8.Encode (16#4E00#);
      Hint : constant String := "Caf" & Guikit.Utf8.Encode (16#E9#);
   begin
      Set_Label (List, 1, Caption, Hint);
      Assert (Natural_Width (List) = 32 and then Natural_Height (List) = 20, "two-column label");
      Build_Frame (List, 2, 4, 100, 40, R, A, Text => Text'Access, Tooltips => Tips'Access);
      Assert (R.First_Element.Y = 10 and then R.First_Element.Height = 8, "small square centered");
      Assert (Text (1).Y = 4 and then Text (1).Height = 20 and then Text (1).Text = Caption, "full text cell");
      Assert (Tips (1).Text = Hint and then A (1).Name = Caption and then A (1).Description = Hint, "UTF-8");
      Assert (Click (List, 33, 23) = 1 and then Click (List, 33, 24) = 0, "caption height");
      Build_Frame (List, 2, 4, 100, 17, R, A, Text => Text'Access);
      Assert (Text (2).Clip_Bottom = 17 and then Text (2).Height = 13, "clip actual glyphs");
      Build_Frame (List, 2, 4, 100, 40, R, A, Tooltips => Tips'Access);
      Assert (Natural_Width (List, Include_Labels => False) = 8
              and then Natural_Height (List, Include_Labels => False) = 8, "compact measurements");
      Assert (A.Last_Element.Width = 8 and then A.Last_Element.Name = Caption
              and then Tips.Last_Element.Width = 8, "accessible name retained without a caption");
      Assert (Click (List, 20, 7) = 0 and then Click (List, 9, 11) = 1, "no invisible caption target");
      Assert (Handle_Key (List, Guikit.Input.Key_Right) and then Focused_Index (List) = 1, "single box");
   end Test_Small_Captions;

   procedure Test_Limits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List : List_State := Create (2, Spacing => 0);
      Huge : List_State := Create (2, Box_Size => Positive'Last, Spacing => Natural'Last);
      R : Rectangle_Command_Vectors.Vector;
      A : Accessibility_Node_Vectors.Vector;
      Edge : constant Natural := Natural'Last;
   begin
      Build_Frame (List, 0, 0, 32, 16, R, A);
      Assert (Click (List, 15, 0) = 1 and then Click (List, 16, 0) = 2, "zero gap boundary");
      Assert (Natural_Width (Huge, Edge) = Edge, "width saturates");
      Set_Checked (Huge, 1, True);
      Set_Focus (Huge, True);
      R.Clear;
      A.Clear;
      Build_Frame (Huge, Edge - 1, Edge - 1, Edge, Edge, R, A, Edge, Hover_X => Edge - 1, Hover_Y => Edge - 1);
      Assert (A.Last_Index = 1 and then A (1).Width = 1 and then A (1).Height = 1, "last drawable pixel");
      Assert (Click (Huge, Integer'First, Integer'First) = 0 and then Click (Huge, Edge - 1, Edge - 1) = 1,
              "extreme pointer positions");
      for Rect of R loop
         Assert (Rect.Width <= Edge - Rect.X and then Rect.Height <= Edge - Rect.Y, "no coordinate overflow");
      end loop;
   end Test_Limits;

   procedure Test_Handlers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      List : List_State := Create;
   begin
      Calls := 0;
      Set_On_Change (List, Record_Change'Access);
      Set_Checked (List, 4, True);
      Assert (Calls = 1 and then Last (4), "attach after creation");
      Set_On_Change (List, null);
      Set_Checked (List, 4, False);
      Assert (Calls = 1 and then not Get_Checked (List, 4), "detach");
      Set_On_Change (List, Record_Change'Access);
      for Operation in 1 .. 4 loop
         begin
            case Operation is
               when 1 => Set_Checked (List, 5, True);
               when 2 => Set_Enabled (List, 5, False);
               when 3 => Set_Label (List, 5, "invalid");
               when others =>
                  if Get_Checked (List, 5) then
                     Assert (False, "invalid read returned true");
                  end if;
            end case;
            Assert (False, "invalid index accepted");
         exception
            when Constraint_Error => null;
         end;
      end loop;
      Assert (Calls = 1 and then Status (List) = [1 .. 4 => False], "invalid operations leave state alone");
   end Test_Handlers;

   overriding function Name (T : Toggle_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit toggle list");
   end Name;

   overriding procedure Register_Tests (T : in out Toggle_Test) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Changes'Access, "selection, notifications and accessible check boxes");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Clipping'Access, "scaled and clipped click targets");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Keyboard'Access, "focus, shortcuts and disabled items");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Labels'Access, "labels, hover, custom dimensions and tooltips");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Visible_Focus'Access, "keyboard focus follows visible enabled boxes");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Small_Captions'Access, "small boxes, Unicode and omitted captions");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Limits'Access, "zero spacing and extreme sizes");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Handlers'Access, "change handlers and invalid indices");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Toggle_Test));
      return Result;
   end Suite;

end Guikit_Suite.Toggle_List;
