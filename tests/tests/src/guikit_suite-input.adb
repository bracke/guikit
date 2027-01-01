with Ada.Numerics.Elementary_Functions;
with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Interfaces.C.Strings;

with Glfw.Input.Keys.Codes;
with Glfw.Input.Keys.Layout;
with Glfw.Windows.Drop.Paths;
with Guikit.Errors;
with Guikit.Input;
with Guikit.Input.Mouse_Buttons;
with Guikit.Code_Highlight;
with Guikit.Draw;
with Guikit.Layout;
with Guikit.Diff_View;
with Guikit.Text_Lines;
with Guikit.Text_Preview;
with Guikit.Utf8;
with Guikit.Input.Shortcut_Names;
with Guikit.Input.Pending;
with Glfw.Input.Mouse;

--  Smoke tests for the domain-free input value types. They confirm the empty
--  modifier set holds no modifiers, that setting one modifier reads back
--  independently of the others, and that the key/direction enumerations expose
--  the expected ordering.
package body Guikit_Suite.Input is

   use AUnit.Assertions;
   use Guikit.Input;

   type Input_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Input_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Input_Test_Case);

   procedure Test_No_Modifiers (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Shortcut_Names (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Code_Highlight (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Text_Preview (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Diff_View (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modifier_Set_Roundtrip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Enumerations (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Layout_Letters (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Glfw_Codes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Drop_Collect (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Error_Reporter (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Mouse_Debounce (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Mouse_Queue_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Pending_Window_Queue (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Navigation_Keys (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Input_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit input value types");
   end Name;

   --  The window's callbacks only queue: typing, a key, more typing come out
   --  in the order they happened (an app that read characters before keys
   --  turned "ab", Backspace, "c" into "ab"); a control character is a key,
   --  not text; a bounced left press and its release are dropped; touchpad
   --  fractions add up to whole notches.
   procedure Test_Pending_Window_Queue (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Guikit.Input.Pending.Event_Kind;
      use type Glfw.Input.Keys.Key;
      Window : aliased Guikit.Input.Pending.Pending_Window;
      Item   : Guikit.Input.Pending.Event;
      Taken  : Boolean;
      None   : constant Glfw.Input.Keys.Modifiers := (others => False);

      procedure Expect (Kind : Guikit.Input.Pending.Event_Kind; What : String) is
      begin
         Window.Take (Item, Taken);
         AUnit.Assertions.Assert (Taken and then Item.Kind = Kind, What);
      end Expect;
   begin
      Window'Access.Character_Entered ('a');
      Window'Access.Key_Changed (Glfw.Input.Keys.Backspace, 0, Glfw.Input.Keys.Press, None);
      Window'Access.Character_Entered (Wide_Wide_Character'Val (8));
      Window'Access.Character_Entered ('c');
      Expect (Guikit.Input.Pending.Character_Input, "the first character comes first");
      AUnit.Assertions.Assert (Item.Code = Character'Pos ('a'), "and it is 'a'");
      Expect (Guikit.Input.Pending.Key_Input, "then the key pressed between the characters");
      AUnit.Assertions.Assert (Item.Key = Glfw.Input.Keys.Backspace, "which is Backspace");
      Expect (Guikit.Input.Pending.Character_Input, "then the next character; a control character is no text");
      AUnit.Assertions.Assert (Item.Code = Character'Pos ('c'), "and it is 'c'");

      Window'Access.Mouse_Button_Changed (Glfw.Input.Mouse.Left_Button, Glfw.Input.Pressed, None);
      Window'Access.Mouse_Button_Changed (Glfw.Input.Mouse.Left_Button, Glfw.Input.Released, None);
      Window'Access.Mouse_Button_Changed (Glfw.Input.Mouse.Left_Button, Glfw.Input.Pressed, None);
      Window'Access.Mouse_Button_Changed (Glfw.Input.Mouse.Left_Button, Glfw.Input.Released, None);
      Expect (Guikit.Input.Pending.Button_Input, "the press is queued");
      AUnit.Assertions.Assert (Item.Pressed, "as a press");
      Expect (Guikit.Input.Pending.Button_Input, "and its release");
      AUnit.Assertions.Assert (not Item.Pressed, "as a release");

      for Swipe in 1 .. 3 loop
         Window'Access.Mouse_Scrolled (0.0, 0.4);
      end loop;
      Expect (Guikit.Input.Pending.Scroll_Input, "three small swipes make a whole notch, not none");
      AUnit.Assertions.Assert (Item.Notches = 1, "of one");
      Window.Take (Item, Taken);
      AUnit.Assertions.Assert (not Taken, "the bounced press and release were dropped, and nothing else waits");

      --  The pointer over the window, then gone: Wayland reports no motion
      --  outside it, so only the leave callback can say it is away.
      Window'Access.Mouse_Position_Changed (40.5, 12.0);
      AUnit.Assertions.Assert
        (Window.Mouse_X = 40 and then Window.Mouse_Y = 12, "the pointer's position follows it over the window");
      Window.Clear_Dirty;
      Window'Access.Mouse_Entered (Glfw.Input.Mouse.Leaving);
      AUnit.Assertions.Assert
        (Window.Mouse_X = -1 and then Window.Mouse_Y = -1, "leaving the window puts the pointer nowhere");
      AUnit.Assertions.Assert (Window.Dirty, "and asks for a frame, so the hover is redrawn away");
      Window'Access.Mouse_Entered (Glfw.Input.Mouse.Entering);
      Window'Access.Mouse_Position_Changed (3.0, 4.0);
      AUnit.Assertions.Assert
        (Window.Mouse_X = 3 and then Window.Mouse_Y = 4, "coming back, it follows the pointer again");
   end Test_Pending_Window_Queue;

   procedure Test_Long_Search (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package TP renames Guikit.Text_Preview;
      package DV renames Guikit.Diff_View;
      function Line (Index : Positive) return String is
        (if Index = 1 then [1 .. 1_000_000 => 'a', 1_000_001 => 'B'] else "");
      Rows : constant DV.Row_Vectors.Vector := [DV.Row'(Left => 1, Right => 1, others => <>)];
      Found : constant TP.Match_Vectors.Vector := TP.Find (1, Line'Access, "aaaab");
      Both : constant DV.Match_Vectors.Vector := DV.Find (Rows, Line'Access, Line'Access, "aaaab");
   begin
      Assert (Found.Last_Index = 1 and then Found (1).First = 999_997 and then Found (1).Last = 1_000_001,
              "long line end match");
      Assert (Both.Last_Index = 2 and then Both (1).First = 999_996 and then Both (2).On_Right,
              "same long match on both sides");
   end Test_Long_Search;

   overriding procedure Register_Tests (T : in out Input_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_No_Modifiers'Access, "No_Modifiers holds no modifier keys");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Shortcut_Names'Access, "a shortcut is worded in Ctrl, Shift, Alt, Super order with the app's words");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Code_Highlight'Access, "a line of source is split into keywords, comments, literals and numbers");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Text_Preview'Access, "a text preview wraps, scrolls and colours its lines");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Diff_View'Access, "a diff view aligns, tints and hit-tests two texts side by side");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Navigation_Keys'Access,
         "navigation keys map to grid moves and list steps; Control_Only is Control alone");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Modifier_Set_Roundtrip'Access, "setting one modifier reads back without touching the rest");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Enumerations'Access, "key and navigation enumerations expose the expected ordering");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Layout_Letters'Access, "a layout's letter names its key; other names keep the pressed key");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Glfw_Codes'Access, "GLFW keys and modifiers map to guikit's, the + and - families included");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Drop_Collect'Access, "a drop's paths are kept in order, nulls left out, up to the limit");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Error_Reporter'Access, "a noted exception reaches the application's reporter, and never raises");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Mouse_Debounce'Access,
         "mouse changes queue in order; a bounce press withdraws its held-back release");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Mouse_Queue_Order'Access,
         "mouse changes keep their order, place and modifiers; bounces are dropped; the queue is bounded");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Pending_Window_Queue'Access,
         "a pending window queues typing, keys, buttons and whole scroll notches in order");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Long_Search'Access, "large preview and diff lines with overlapping prefixes");
   end Register_Tests;

   procedure Test_No_Modifiers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      for Key in Modifier_Key loop
         Assert (not No_Modifiers (Key), "No_Modifiers has no modifier held");
      end loop;
   end Test_No_Modifiers;

   procedure Test_Modifier_Set_Roundtrip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Modifiers : Modifier_Set := No_Modifiers;
   begin
      Modifiers (Control_Key) := True;
      Assert (Modifiers (Control_Key), "the set control modifier reads back as held");
      Assert (not Modifiers (Shift_Key), "the shift modifier stays unheld");
      Assert (not Modifiers (Alt_Key), "the alt modifier stays unheld");
      Assert (not Modifiers (Meta_Key), "the meta modifier stays unheld");

      Modifiers (Shift_Key) := True;
      Assert (Modifiers (Shift_Key) and then Modifiers (Control_Key),
              "a second modifier can be held alongside the first");
   end Test_Modifier_Set_Roundtrip;

   procedure Test_Enumerations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Navigation_Direction'First = Move_Left, "Move_Left is the first navigation direction");
      Assert (Navigation_Direction'Last = Move_Down, "Move_Down is the last navigation direction");
      Assert (Key_Code'First = Key_Unknown, "Key_Unknown is the first key code");
      Assert (Modifier_Key'Pos (Shift_Key) < Modifier_Key'Pos (Control_Key),
              "the shift modifier precedes the control modifier");
      Assert (Key_Code'Pos (Key_Return) /= Key_Code'Pos (Key_Escape),
              "distinct keys have distinct positions");
   end Test_Enumerations;

   procedure Test_Navigation_Keys (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Grid_Navigation_Of (Key_Up) = (Grid_Step, Move_Up), "Up steps up");
      Assert (Grid_Navigation_Of (Key_Left) = (Grid_Step, Move_Left), "Left steps left");
      Assert (Grid_Navigation_Of (Key_Home).Move = Grid_First, "Home is the first row");
      Assert (Grid_Navigation_Of (Key_End).Move = Grid_Last, "End is the last row");
      Assert (Grid_Navigation_Of (Key_Page_Up).Move = Grid_Page_Up, "Page Up pages up");
      Assert (Grid_Navigation_Of (Key_Page_Down).Move = Grid_Page_Down, "Page Down pages down");
      Assert (Grid_Navigation_Of (Key_A).Move = No_Grid_Move, "a letter is no navigation key");

      Assert (List_Step (Grid_Navigation_Of (Key_Down), 10) = 1, "Down is one row on");
      Assert (List_Step (Grid_Navigation_Of (Key_Up), 10) = -1, "Up is one row back");
      Assert (List_Step (Grid_Navigation_Of (Key_Left), 10) = 0, "Left does not step a plain list");
      Assert (List_Step (Grid_Navigation_Of (Key_Left), 10, Across => True) = -1, "but steps a list laid across");
      Assert (List_Step (Grid_Navigation_Of (Key_Home), 10) = -10, "Home goes past the first row");
      Assert (List_Step (Grid_Navigation_Of (Key_End), 10) = 10, "End goes past the last row");
      Assert (List_Step (Grid_Navigation_Of (Key_Page_Down), 10) = 0, "a list measures its own page");

      Assert (Control_Only ([Control_Key => True, others => False]), "Control alone");
      Assert (not Control_Only ([Control_Key => True, Shift_Key => True, others => False]), "not with Shift");
      Assert (not Control_Only (No_Modifiers), "not with none");
   end Test_Navigation_Keys;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Input_Test_Case));
      return Result;
   end Suite;

   --  QWERTZ: the key GLFW calls Y is named "z" there, so Ctrl+Z is Undo.
   procedure Test_Layout_Letters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Glfw.Input.Keys;
      function Named (Name : String; Pressed : Key) return Key renames Glfw.Input.Keys.Layout.Letter_Named;
   begin
      Assert (Named ("z", Y) = Z and then Named ("Z", Y) = Z, "the layout's z is Z, either case");
      Assert (Named ("a", Q) = A, "a is A");
      Assert (Named ("1", Key_1) = Key_1, "a digit keeps the pressed key");
      Assert (Named ("", Y) = Y, "no name keeps it");
      Assert (Named ("ab", Y) = Y, "a longer name keeps it");
      Assert (Named ("-", Minus) = Minus, "a sign keeps it");
      Assert (Named (Character'Val (16#C3#) & Character'Val (16#BC#), Semicolon) = Semicolon,
              "a letter outside ASCII (u-umlaut) keeps it");
   end Test_Layout_Letters;

   procedure Test_Glfw_Codes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package Codes renames Glfw.Input.Keys.Codes;
      Mods : Glfw.Input.Keys.Modifiers := (others => False);
   begin
      Assert (Codes.To_Key_Code (Glfw.Input.Keys.A) = Key_A, "a letter is its letter");
      Assert (Codes.To_Key_Code (Glfw.Input.Keys.Numpad_Enter) = Key_Return, "both Enter keys are Return");
      Assert (Codes.To_Key_Code (Glfw.Input.Keys.Right_Bracket) = Key_Equal, "] is in the + family (German +)");
      Assert (Codes.To_Key_Code (Glfw.Input.Keys.Numpad_Add) = Key_Equal, "so is the numpad +");
      Assert (Codes.To_Key_Code (Glfw.Input.Keys.Slash) = Key_Minus, "/ is in the - family (German -)");
      Assert (Codes.To_Key_Code (Glfw.Input.Keys.Caps_Lock) = Key_Unknown, "a key guikit does not name is unknown");
      Assert (Codes.To_Modifiers (Mods) = No_Modifiers, "no modifiers held");
      Mods.Super := True;
      Mods.Shift := True;
      Assert (Codes.To_Modifiers (Mods) (Meta_Key) and then Codes.To_Modifiers (Mods) (Shift_Key)
              and then not Codes.To_Modifiers (Mods) (Control_Key),
              "Super is Meta, and each modifier reads back alone");
   end Test_Glfw_Codes;

   procedure Test_Drop_Collect (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Interfaces.C.Strings;
      use type Interfaces.C.size_t;
      Raw : chars_ptr_array := [New_String ("/a"), Null_Ptr, New_String ("/b"), New_String ("/c")];

      --  The drop callback reads GLFW's array the same way: entry by entry.
      function Entry_At (Index : Positive) return chars_ptr is (Raw (Raw'First + Interfaces.C.size_t (Index - 1)));

      All_Kept : constant Glfw.Windows.Drop.Paths.Path_Vectors.Vector :=
        Glfw.Windows.Drop.Paths.Collect (Raw'Length, Entry_At'Access, 10);
      Two      : constant Glfw.Windows.Drop.Paths.Path_Vectors.Vector :=
        Glfw.Windows.Drop.Paths.Collect (Raw'Length, Entry_At'Access, 2);
      None     : constant Glfw.Windows.Drop.Paths.Path_Vectors.Vector :=
        Glfw.Windows.Drop.Paths.Collect (0, Entry_At'Access, 10);
   begin
      Assert (Natural (All_Kept.Length) = 3 and then All_Kept (1) = "/a" and then All_Kept (3) = "/c",
              "every path, in order, the null left out");
      Assert (Natural (Two.Length) = 2 and then Two (2) = "/b", "no more than the limit");
      Assert (None.Is_Empty, "an empty drop has no paths");
      for Item of Raw loop
         Free (Item);
      end loop;
   end Test_Drop_Collect;

   Reported : Ada.Strings.Unbounded.Unbounded_String;

   procedure Record_Report (Occurrence : Ada.Exceptions.Exception_Occurrence; Where : String) is
   begin
      Reported := Ada.Strings.Unbounded.To_Unbounded_String
        (Where & ":" & Ada.Exceptions.Exception_Name (Occurrence));
   end Record_Report;

   procedure Fail_Report (Occurrence : Ada.Exceptions.Exception_Occurrence; Where : String) is
   begin
      raise Program_Error with Where & Ada.Exceptions.Exception_Name (Occurrence);
   end Fail_Report;

   procedure Test_Error_Reporter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Ada.Strings.Unbounded.Unbounded_String;
   begin
      Reported := Ada.Strings.Unbounded.Null_Unbounded_String;
      begin
         raise Constraint_Error;
      exception
         when Error : Constraint_Error =>
            Guikit.Errors.Note (Error, "Before");
            Guikit.Errors.Set_Reporter (Record_Report'Access);
            Guikit.Errors.Note (Error, "Guikit.Test");
            Assert (Reported = "Guikit.Test:CONSTRAINT_ERROR", "the reporter is told what and where");
            Guikit.Errors.Set_Reporter (Fail_Report'Access);
            Guikit.Errors.Note (Error, "Guikit.Test");
            Guikit.Errors.Set_Reporter (null);
            Reported := Ada.Strings.Unbounded.Null_Unbounded_String;
            Guikit.Errors.Note (Error, "After");
            Assert (Reported = "", "without a reporter nothing is told");
      end;
   end Test_Error_Reporter;

   procedure Test_Mouse_Debounce (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package MB renames Guikit.Input.Mouse_Buttons;
      use type Ada.Real_Time.Time;
      use type Ada.Real_Time.Time_Span;
      use type MB.Button_Kind;
      Queue   : MB.Button_Event_Vectors.Vector;
      Last    : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Start   : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Bounced : Boolean;
      Taken   : Boolean;
      Drained : MB.Button_Event;

      function Millis (Count : Natural) return Ada.Real_Time.Time is (Start + Ada.Real_Time.Milliseconds (Count));

      function Change (Button : MB.Button_Kind; Pressed : Boolean; At_Millis : Natural) return MB.Button_Event is
        (Button => Button, Pressed => Pressed, X => 5.0, Y => 5.0, Modifiers => No_Modifiers, Dragged => False,
         At_Time => Millis (At_Millis));
   begin
      Assert (MB.Left_Press_Debounce < MB.Double_Click_Interval, "the debounce never swallows a double click");
      MB.Queue_Event (Queue, Last, Change (MB.Left_Mouse_Button, True, 0), Bounced);
      Assert (not Bounced, "a first press is no bounce");
      MB.Next_Ready (Queue, Millis (1), Drained, Taken);
      Assert (Taken and then Drained.Pressed, "a press drains at once");

      MB.Queue_Event (Queue, Last, Change (MB.Left_Mouse_Button, False, 5), Bounced);
      MB.Next_Ready (Queue, Millis (6), Drained, Taken);
      Assert (not Taken, "a release inside its debounce window is held back");
      MB.Queue_Event (Queue, Last, Change (MB.Left_Mouse_Button, True, 10), Bounced);
      Assert (Bounced and then Queue.Is_Empty, "a bounce press withdraws the held-back release with itself");

      MB.Queue_Event (Queue, Last, Change (MB.Left_Mouse_Button, False, 500), Bounced);
      MB.Queue_Event (Queue, Last, Change (MB.Right_Mouse_Button, True, 510), Bounced);
      MB.Next_Ready (Queue, Millis (500) + MB.Left_Press_Debounce, Drained, Taken);
      Assert (Taken and then Drained.Button = MB.Left_Mouse_Button, "an old enough release drains first");
      MB.Next_Ready (Queue, Millis (600), Drained, Taken);
      Assert (Taken and then Drained.Button = MB.Right_Mouse_Button, "the change after it follows, in order");
      Assert (MB.Ready_At (Queue) = Ada.Real_Time.Time_Last, "an empty queue never wakes the loop");
   end Test_Mouse_Debounce;

   --  Mouse button changes wait in arrival order, each with where it happened
   --  and the modifiers held then; a bounce's press is dropped together with
   --  its release, so a held drag is not ended by it; and no more than
   --  Max_Pending_Events wait.
   procedure Test_Mouse_Queue_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package MB renames Guikit.Input.Mouse_Buttons;
      use type Ada.Real_Time.Time;
      --  Glfw.Input.Mouse.Coordinate, named by its type: this suite's project
      --  imports guikit, not the GLFW binding that declares the subtype.
      subtype Coordinate is Interfaces.C.double;
      use type Interfaces.C.double;
      use type MB.Button_Kind;
      Queue   : MB.Button_Event_Vectors.Vector;
      Last    : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Start   : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Bounced : Boolean;
      Ctrl    : Modifier_Set := No_Modifiers;

      function Millis (Count : Natural) return Ada.Real_Time.Time is (Start + Ada.Real_Time.Milliseconds (Count));

      function Event
        (Button    : MB.Button_Kind;
         Pressed   : Boolean;
         X         : Coordinate;
         At_Millis : Natural;
         Modifiers : Modifier_Set := No_Modifiers)
         return MB.Button_Event is
        (Button => Button, Pressed => Pressed, X => X, Y => X + 1.0, Modifiers => Modifiers, Dragged => False,
         At_Time => Millis (At_Millis));
   begin
      Ctrl (Control_Key) := True;
      MB.Queue_Event (Queue, Last, Event (MB.Left_Mouse_Button, True, 10.0, 0, Ctrl), Bounced);
      Assert (not Bounced, "a first press is no bounce");
      MB.Queue_Event (Queue, Last, Event (MB.Left_Mouse_Button, False, 10.0, 100), Bounced);
      MB.Queue_Event (Queue, Last, Event (MB.Right_Mouse_Button, True, 20.0, 200), Bounced);
      MB.Queue_Event (Queue, Last, Event (MB.Left_Mouse_Button, True, 30.0, 300), Bounced);
      Assert (not Bounced, "a press well after the last one is no bounce");

      Assert (Natural (Queue.Length) = 4, "every change waits");
      Assert (Queue (1).Button = MB.Left_Mouse_Button and then Queue (1).Pressed and then Queue (1).X = 10.0,
              "the first press comes first, where it went down");
      Assert (Queue (1).Modifiers (Control_Key), "a press keeps the modifiers held when it happened");
      Assert (Queue (2).Button = MB.Left_Mouse_Button and then not Queue (2).Pressed,
              "its release follows it");
      Assert (Queue (3).Button = MB.Right_Mouse_Button and then Queue (3).X = 20.0
              and then not Queue (3).Modifiers (Control_Key),
              "a right click keeps its place between the left clicks, with its own modifiers");
      Assert (Queue (4).X = 30.0 and then Queue (4).Y = 31.0, "the second left press keeps its own position");

      --  A switch bounce: release and press again within the debounce window.
      MB.Queue_Event (Queue, Last, Event (MB.Left_Mouse_Button, False, 30.0, 305), Bounced);
      MB.Queue_Event (Queue, Last, Event (MB.Left_Mouse_Button, True, 30.0, 310), Bounced);
      Assert (Bounced, "a press within the debounce window is a bounce");
      Assert (Natural (Queue.Length) = 4, "the bounce's press and its release are both dropped");
      Assert (Queue.Last_Element.Pressed, "the held press stays the last change");

      --  A bounce with no release waiting withdraws nothing else.
      MB.Queue_Event (Queue, Last, Event (MB.Left_Mouse_Button, True, 30.0, 320), Bounced);
      Assert (Bounced and then Natural (Queue.Length) = 4, "a bounce never withdraws a press");

      Queue.Clear;
      for Index in 1 .. MB.Max_Pending_Events + 4 loop
         MB.Queue_Event (Queue, Last, Event (MB.Right_Mouse_Button, True, Coordinate (Index), 1_000),
                         Bounced);
      end loop;
      Assert (Natural (Queue.Length) = MB.Max_Pending_Events, "the queue is bounded");
      Assert (Queue (1).X = 1.0 and then Queue.Last_Element.X = Coordinate (MB.Max_Pending_Events),
              "the oldest changes are the ones kept; later ones are dropped");
   end Test_Mouse_Queue_Order;

   procedure Test_Code_Highlight (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package CH renames Guikit.Code_Highlight;
      use type CH.Language;
      use type CH.Line_State;
      use Ada.Strings.Unbounded;

      --  The line's runs as "kind:text|kind:text", and that they are the line.
      function Runs (Lang : CH.Language; Line : String; State : in out CH.Line_State) return String is
         Result : Unbounded_String;
         Joined : Unbounded_String;
         procedure Visit (First, Last : Positive; Kind : CH.Token_Kind) is
         begin
            Append (Result, (if Length (Result) = 0 then "" else "|") & Kind'Image & ":" & Line (First .. Last));
            Append (Joined, Line (First .. Last));
         end Visit;
      begin
         CH.Classify_Line (Lang, Line, State, Visit'Access);
         Assert (To_String (Joined) = Line, "the runs together are the line: " & Line);
         return To_String (Result);
      end Runs;

      function Runs (Lang : CH.Language; Line : String) return String is
         State : CH.Line_State := CH.Normal;
      begin
         return Runs (Lang, Line, State);
      end Runs;

      State : CH.Line_State := CH.Normal;
   begin
      Assert (CH.Language_Of ("src/main.adb") = CH.Ada_Code, "an .adb file is Ada");
      Assert (CH.Language_Of ("Makefile") = CH.Shell_Code, "a Makefile is read as shell");
      Assert (CH.Language_Of ("notes.txt") = CH.Plain_Text, "a text file is plain");
      Assert (CH.Language_Of ("run", "#!/usr/bin/env python3") = CH.Python_Code, "a first line names the interpreter");
      Assert (CH.Language_Of ("a.b/run") = CH.Plain_Text, "a folder's dot is not an extension");

      Assert (Runs (CH.Ada_Code, "X : constant := 16#FF#; -- note")
              = "PLAIN:X : |KEYWORD:constant|PLAIN: := |NUMBER:16#FF|PLAIN:#; |COMMENT:-- note",
              "Ada: " & Runs (CH.Ada_Code, "X : constant := 16#FF#; -- note"));
      Assert (Runs (CH.Ada_Code, "C := 'a'; N := S'Length;")
              = "PLAIN:C := |TEXT_LITERAL:'a'|PLAIN:; N := S'Length;",
              "Ada tick: " & Runs (CH.Ada_Code, "C := 'a'; N := S'Length;"));
      Assert (Runs (CH.C_Family, "return ""a\""b""; // c")
              = "KEYWORD:return|PLAIN: |TEXT_LITERAL:""a\""b""|PLAIN:; |COMMENT:// c",
              "C: " & Runs (CH.C_Family, "return ""a\""b""; // c"));

      --  A block comment runs over lines.
      Assert (Runs (CH.C_Family, "int x; /* one", State) = "KEYWORD:int|PLAIN: x; |COMMENT:/* one", "block opens");
      Assert (State = CH.In_Block_Comment, "the line leaves the comment open");
      Assert (Runs (CH.C_Family, "", State) = "" and then State = CH.In_Block_Comment, "an empty line keeps it");
      Assert (Runs (CH.C_Family, "two */ int y;", State) = "COMMENT:two */|PLAIN: |KEYWORD:int|PLAIN: y;",
              "block closes");
      Assert (State = CH.Normal, "and the state is normal again");

      Assert (Runs (CH.Shell_Code, "echo $# # count") = "KEYWORD:echo|PLAIN: $# |COMMENT:# count",
              "shell: " & Runs (CH.Shell_Code, "echo $# # count"));
      Assert (Runs (CH.Config_Text, "name = ""x"" # c") = "TAG:name |PLAIN:= |TEXT_LITERAL:""x""|PLAIN: |COMMENT:# c",
              "config: " & Runs (CH.Config_Text, "name = ""x"" # c"));
      Assert (Runs (CH.Json_Text, "  ""a"": [1, true, ""b""]")
              = "PLAIN:  |TAG:""a""|PLAIN:: [|NUMBER:1|PLAIN:, |KEYWORD:true|PLAIN:, |TEXT_LITERAL:""b""|PLAIN:]",
              "json: " & Runs (CH.Json_Text, "  ""a"": [1, true, ""b""]"));
      Assert (Runs (CH.Markup_Text, "<a href=""x"">t</a><!-- c -->")
              = "TAG:<a href=|TEXT_LITERAL:""x""|TAG:>|PLAIN:t|TAG:</a>|COMMENT:<!-- c -->",
              "markup: " & Runs (CH.Markup_Text, "<a href=""x"">t</a><!-- c -->"));
      Assert (Runs (CH.Markdown_Text, "## Title") = "TAG:## Title", "a heading is a tag");
      Assert (Runs (CH.Plain_Text, "if x then") = "PLAIN:if x then", "plain text is one run");

      Assert (CH.Language_Of ("q.SQL") = CH.Sql_Code and then CH.Language_Of ("Gemfile") = CH.Ruby_Code
              and then CH.Language_Of ("a.ps1") = CH.Powershell_Code and then CH.Language_Of ("x.bat") = CH.Batch_Text
              and then CH.Language_Of ("run", "#!/usr/bin/perl -w") = CH.Perl_Code,
              "the later languages are told by name and first line");
      Assert (Runs (CH.Sql_Code, "SELECT a FROM t -- all")
              = "KEYWORD:SELECT|PLAIN: a |KEYWORD:FROM|PLAIN: t |COMMENT:-- all",
              "sql: " & Runs (CH.Sql_Code, "SELECT a FROM t -- all"));
      State := CH.Normal;
      Assert (Runs (CH.Lua_Code, "local x --[[ a", State) = "KEYWORD:local|PLAIN: x |COMMENT:--[[ a"
              and then State = CH.In_Block_Comment,
              "lua opens a block comment: " & Runs (CH.Lua_Code, "local x --[[ a"));
      Assert (Runs (CH.Lua_Code, "b ]] return 1 -- c", State)
              = "COMMENT:b ]]|PLAIN: |KEYWORD:return|PLAIN: |NUMBER:1|PLAIN: |COMMENT:-- c",
              "lua closes it");
      Assert (Runs (CH.Pascal_Code, "begin x := 'it''s'; { c } end")
              = "KEYWORD:begin|PLAIN: x := |TEXT_LITERAL:'it''s'|PLAIN:; |COMMENT:{ c }|PLAIN: |KEYWORD:end",
              "pascal: " & Runs (CH.Pascal_Code, "begin x := 'it''s'; { c } end"));
      Assert (Runs (CH.Haskell_Code, "let x' = 'a' in x' -- c")
              = "KEYWORD:let|PLAIN: x' = |TEXT_LITERAL:'a'|PLAIN: |KEYWORD:in|PLAIN: x' |COMMENT:-- c",
              "haskell: " & Runs (CH.Haskell_Code, "let x' = 'a' in x' -- c"));
      Assert (Runs (CH.Tex_Text, "\section{A} 5\% % note") = "KEYWORD:\section|PLAIN:{A} 5\% |COMMENT:% note",
              "tex: " & Runs (CH.Tex_Text, "\section{A} 5\% % note"));
      Assert (Runs (CH.Batch_Text, "REM hello") = "COMMENT:REM hello"
              and then Runs (CH.Batch_Text, "if exist a goto b")
              = "KEYWORD:if|PLAIN: |KEYWORD:exist|PLAIN: a |KEYWORD:goto|PLAIN: b",
              "batch: " & Runs (CH.Batch_Text, "if exist a goto b"));
      --  A log: its times, tags, labels and headings, and its words for how it went.
      Assert (CH.Language_Of ("bisect-build.log") = CH.Log_Text and then CH.Language_Of ("a.log.1") = CH.Log_Text
              and then CH.Language_Of ("/var/log/syslog") = CH.Log_Text and then CH.Language_Of ("log") = CH.Plain_Text,
              "a log is told by its name, a rotated one too");
      Assert (Runs (CH.Log_Text, "   [Ada]          my-errors.adb")
              = "PLAIN:   |TAG:[Ada]|PLAIN:          my-errors.adb",
              "a tag, and no error in a file's name: " & Runs (CH.Log_Text, "   [Ada]          my-errors.adb"));
      Assert (Runs (CH.Log_Text, "Compile") = "KEYWORD:Compile", "a heading");
      Assert (Runs (CH.Log_Text, "Note: Building a=1.1.0...")
              = "KEYWORD:Note|PLAIN:: Building |TAG:a|PLAIN:=|NUMBER:1.1.0|PLAIN:...",
              "a label, a key and its value: " & Runs (CH.Log_Text, "Note: Building a=1.1.0..."));
      Assert (Runs (CH.Log_Text, "2026-12-28T12:00:01.5Z [WARN] low, 91%")
              = "COMMENT:2026-12-28T12:00:01.5Z|PLAIN: |CAUTION:[WARN]|PLAIN: low, |NUMBER:91%",
              "a time and a level: " & Runs (CH.Log_Text, "2026-12-28T12:00:01.5Z [WARN] low, 91%"));
      Assert (Runs (CH.Log_Text, "Dec 28 12:00:01 host: error: no")
              = "COMMENT:Dec 28 12:00:01|PLAIN: |KEYWORD:host|PLAIN:: |FAILURE:error|PLAIN:: no",
              "a system log's time: " & Runs (CH.Log_Text, "Dec 28 12:00:01 host: error: no"));
      Assert (Runs (CH.Log_Text, "Success: done") = "TEXT_LITERAL:Success|PLAIN:: done", "a success");
      Assert (Runs (CH.Log_Text, "0 errors, 2 warnings")
              = "NUMBER:0|PLAIN: errors, |NUMBER:2|PLAIN: |CAUTION:warnings"
              and then Runs (CH.Log_Text, "Errors: 0") = "KEYWORD:Errors|PLAIN:: |NUMBER:0",
              "none of them is no failure");
      Assert (Runs (CH.Log_Text, "say ""error"" ""open") = "PLAIN:say |TEXT_LITERAL:""error""|PLAIN: ""open",
              "a quote is one only when it is closed");
      Assert (Runs (CH.Log_Text, "[") = "PLAIN:[" and then Runs (CH.Log_Text, "[]:") = "PLAIN:[]:"
              and then Runs (CH.Log_Text, "  ") = "PLAIN:  " and then Runs (CH.Log_Text, """") = "PLAIN:"""
              and then Runs (CH.Log_Text, "...") = "PLAIN:...",
              "odd lines are plain");
      Assert (Runs (CH.Ruby_Code, "def f # c") = "KEYWORD:def|PLAIN: f |COMMENT:# c", "ruby");
      Assert (Runs (CH.Powershell_Code, "if ($a) { return } # c")
              = "KEYWORD:if|PLAIN: ($a) { |KEYWORD:return|PLAIN: } |COMMENT:# c",
              "powershell: " & Runs (CH.Powershell_Code, "if ($a) { return } # c"));
   end Test_Code_Highlight;

   Preview_Wide : constant String := "word one two three four five six seven " & String'(1 .. 90 => 'x') & " end";

   function Preview_Line (Index : Positive) return String is
     (case Index is
         when 1      => "procedure Main is  -- start",
         when 2      => "",
         when 3      => Preview_Wide,
         when others => "   X : Integer :=" & Index'Image & ";");

   --  Left: one, two, three, four, five. Right: one, 2, three, five, six.
   function Diff_Left (Index : Positive) return String is
     (case Index is
         when 1 => "one", when 2 => "two word", when 3 => "three", when 4 => "four", when others => "five");

   function Diff_Right (Index : Positive) return String is
     (case Index is
         when 1 => "one", when 2 => "two ward", when 3 => "three", when 4 => "five",
         when others => ASCII.HT & "six" & ASCII.LF);

   procedure Test_Diff_View (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package DV renames Guikit.Diff_View;
      use Ada.Strings.Unbounded;
      use type Guikit.Draw.Render_Color;
      use type DV.Row_Kind;
      use type DV.Hit_Kind;
      use type DV.Match;
      LH      : constant Positive := 20;
      Cell    : constant Positive := Guikit.Layout.Caret_Advance_Width (LH);
      Changes : DV.Change_Vectors.Vector;
      Rows    : DV.Row_Vectors.Vector;
      Layout  : DV.View_Layout;
      Rects   : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Tris    : Guikit.Draw.Triangle_Command_Vectors.Vector;
      Text    : Guikit.Draw.Text_Command_Vectors.Vector;
      Found   : DV.Hit;

      function Tinted (Color : Guikit.Draw.Render_Color; Y : Natural) return Natural is
         Result : Natural := 0;
      begin
         for Command of Rects loop
            if Command.Color = Color and then Command.Y = Y then
               Result := Result + 1;
            end if;
         end loop;
         return Result;
      end Tinted;

      function Wrote (Piece : String) return Boolean is
        (for some Command of Text => To_String (Command.Text) = Piece);
   begin
      --  Line 2 changed, line 4 removed, a line added at the end.
      Changes.Append (DV.Change'(1, 2, 1, 2));
      Changes.Append (DV.Change'(3, 4, 3, 3));
      Changes.Append (DV.Change'(5, 5, 4, 5));
      Rows := DV.Rows_Of (5, 5, Changes);
      Assert (Natural (Rows.Length) = 6, "five lines each, one removed and one added: six rows");
      Assert (Rows (1).Kind = DV.Same and then Rows (1).Left = 1 and then Rows (1).Right = 1, "row 1 is the same");
      Assert (Rows (2).Kind = DV.Changed and then Rows (2).Change = 1 and then Rows (2).Leads, "row 2 changed");
      Assert (Rows (4).Kind = DV.Left_Only and then Rows (4).Left = 4 and then Rows (4).Right = 0,
              "a removed line faces a gap");
      Assert (Rows (5).Kind = DV.Same and then Rows (5).Left = 5 and then Rows (5).Right = 4,
              "the lines after it stand opposite again");
      Assert (Rows (6).Kind = DV.Right_Only and then Rows (6).Right = 5 and then Rows (6).Change = 3,
              "an added line faces a gap");
      Assert (DV.First_Row_Of (Rows, 2) = 4 and then DV.First_Row_Of (Rows, 9) = 0, "a change's first row");
      Changes.Clear;
      Changes.Append (DV.Change'(0, 1, 0, 3));
      Assert (Natural (DV.Rows_Of (2, 4, Changes).Length) = 4
              and then DV.Rows_Of (2, 4, Changes) (2).Kind = DV.Right_Only
              and then not DV.Rows_Of (2, 4, Changes) (2).Leads,
              "a change longer on one side pairs what it can; only its first row leads");

      Layout := DV.Layout_Of (10, 30, 900, 4 * LH + 5, 5, 5, LH);
      Assert (Layout.Rows_Shown = 4, "whole rows only");
      Assert (Layout.Left_X = 10 and then Layout.Middle_X = 10 + Layout.Side_Width
              and then Layout.Right_X = Layout.Middle_X + Layout.Middle_Width
              and then Layout.Right_X + Layout.Side_Width <= Layout.Bar_X,
              "left, middle, right, then the thumb's room");
      Assert (Layout.Gutter_Width = 4 * Cell, "line numbers get three digits' room at least");
      Assert (DV.Max_Scroll (6, Layout) = 2 and then DV.Max_Scroll (3, Layout) = 0, "scrolls until the last row");
      Assert (DV.Scroll_To_Show (6, 6, Layout) = 2 and then DV.Scroll_To_Show (1, 6, Layout) = 0,
              "a jump shows the row, within what scrolls");

      Assert (DV.Scroll_At (6, Layout, -9, LH) = 0 and then DV.Scroll_At (6, Layout, 9_999, LH) = 2
              and then DV.Scroll_At (3, Layout, 40, LH) = 0,
              "a thumb dragged past an end stays there; with nothing to scroll it does nothing");
      Assert (DV.Scroll_At (100, Layout, DV.Thumb_Of (100, Layout, 96, LH).Offset, LH) = 96
              and then DV.Thumb_Of (3, Layout, 0, LH).Length = 0, "a thumb's own place is its scroll offset");
      Assert (DV.Shown_Text (ASCII.HT & "six" & ASCII.LF) = "    six", "a tab widens to the stop; no line end");
      Assert (DV.Shown_Text ("ab" & ASCII.HT & "c" & ASCII.CR & ASCII.LF) = "ab  c", "a tab after text");

      DV.Draw (Rects, Tris, Text, 2000, 2000, Layout, Rows, Diff_Left'Access, Diff_Right'Access,
               Current_Change => 1, Line_Height => LH);
      Assert (Wrote ("one") and then Wrote ("two word") and then Wrote ("two ward"), "both sides' text is drawn");
      Assert (Wrote ("1") and then Wrote ("4"), "with line numbers");
      Assert (not Wrote ("    six"), "a row past the view is not drawn");
      Assert (Tinted (Guikit.Draw.Diff_Removed_Color, 30 + LH) = 1
              and then Tinted (Guikit.Draw.Diff_Added_Color, 30 + LH) = 1,
              "a changed row is tinted on both sides");
      Assert (Tinted (Guikit.Draw.Diff_Removed_Strong_Color, 30 + LH) = 1
              and then Tinted (Guikit.Draw.Diff_Added_Strong_Color, 30 + LH) = 1,
              "and the part that differs stronger");
      for Command of Rects loop
         if Command.Color = Guikit.Draw.Diff_Removed_Strong_Color then
            Assert (Command.Width = Cell, "only the one differing character (o / a):" & Command.Width'Image);
            Assert (Command.X = Layout.Left_X + Layout.Gutter_Width + Cell / 2 + 5 * Cell,
                    "at its cell");
         end if;
      end loop;
      Assert (Tinted (Guikit.Draw.Diff_Removed_Color, 30 + 3 * LH) = 1
              and then Tinted (Guikit.Draw.Alternate_Row_Color, 30 + 3 * LH) = 1,
              "a removed line is tinted, the gap facing it greyed");
      Assert (Tinted (Guikit.Draw.Diff_Removed_Color, 30) = 0, "a row that is the same is not tinted");
      Assert (Tinted (Guikit.Draw.Selected_Item_Color, 30 + LH) = 1, "the current change is marked in the middle");
      Assert (Natural (Tris.Length) = 4, "each change shown has its two arrows");

      Found := DV.Hit_Test (Layout, Rows, 0, Layout.Middle_X + 3, 30 + LH + 2, LH);
      Assert (Found.Kind = DV.Copy_To_Right_Hit and then Found.Change = 1, "the first arrow copies to the right");
      Found := DV.Hit_Test (Layout, Rows, 0, Layout.Middle_X + Layout.Middle_Width - 3, 30 + LH + 2, LH);
      Assert (Found.Kind = DV.Copy_To_Left_Hit and then Found.Change = 1, "the second to the left");
      Found := DV.Hit_Test (Layout, Rows, 0, Layout.Left_X + 50, 30 + 3 * LH + 2, LH);
      Assert (Found.Kind = DV.Row_Hit and then Found.Row = 4 and then Found.Change = 2, "a row of a change");
      Found := DV.Hit_Test (Layout, Rows, 2, Layout.Left_X + 50, 30 + 3 * LH + 2, LH);
      Assert (Found.Row = 6, "scrolled, the rows under the pointer are later ones");
      Found := DV.Hit_Test (Layout, Rows, 0, Layout.Middle_X + 3, 30 + 2, LH);
      Assert (Found.Kind = DV.Row_Hit and then Found.Change = 0, "no arrow where no change starts");
      Assert (DV.Hit_Test (Layout, Rows, 0, 5, 30 + 2, LH).Kind = DV.No_Hit
              and then DV.Hit_Test (Layout, Rows, 0, Layout.Left_X + 5, 20, LH).Kind = DV.No_Hit,
              "outside the view is nothing");

      --  Scrolled sideways, the text and the stronger tint move with it.
      Rects.Clear;
      Text.Clear;
      Tris.Clear;
      DV.Draw (Rects, Tris, Text, 2000, 2000, Layout, Rows, Diff_Left'Access, Diff_Right'Access,
               Column_Scroll => 4, Line_Height => LH);
      Assert (Wrote ("word") and then Wrote ("ward") and then not Wrote ("two word"),
              "cells scrolled off the left are not drawn");
      for Command of Rects loop
         if Command.Color = Guikit.Draw.Diff_Added_Strong_Color then
            Assert (Command.X = Layout.Right_X + Layout.Gutter_Width + Cell / 2 + Cell, "the tint follows");
         end if;
      end loop;

      --  A search finds either side's text as it is shown, left before right.
      declare
         Matches : constant DV.Match_Vectors.Vector := DV.Find (Rows, Diff_Left'Access, Diff_Right'Access, "TWO");
         Six     : constant DV.Match_Vectors.Vector := DV.Find (Rows, Diff_Left'Access, Diff_Right'Access, "six");
         Marked  : Natural := 0;
         Narrow  : DV.View_Layout := Layout;
      begin
         Assert (Natural (Matches.Length) = 2
                 and then Matches (1) = DV.Match'(2, False, 0, 3) and then Matches (2) = DV.Match'(2, True, 0, 3),
                 "both sides of the row, whatever the case");
         Assert (Six.Last_Element.On_Right and then Six.Last_Element.First = 4, "counted after a widened tab");
         Assert (DV.Find (Rows, Diff_Left'Access, Diff_Right'Access, "").Is_Empty, "nothing finds nothing");
         Rects.Clear;
         DV.Draw (Rects, Tris, Text, 2000, 2000, Layout, Rows, Diff_Left'Access, Diff_Right'Access,
                  Column_Scroll => 1, Line_Height => LH, Matches => Matches, Current_Match => 2);
         for Command of Rects loop
            if Command.Color = Guikit.Draw.Syntax_Match_Color then
               Marked := Marked + 1;
               Assert (Command.Width = 2 * Cell and then Command.Y = 30 + LH, "what is scrolled off is not marked");
            elsif Command.Color = Guikit.Draw.Accent_Orange_Color then
               Assert (Command.X >= Layout.Right_X, "only the current match is framed");
            end if;
         end loop;
         Assert (Marked = 2 and then Tinted (Guikit.Draw.Accent_Orange_Color, 30 + LH) = 3, "both are marked");
         Narrow.Columns := 20;
         Assert (DV.Column_Scroll_To_Show ((1, False, 5, 9), Narrow, 0) = 0
                 and then DV.Column_Scroll_To_Show ((1, False, 50, 55), Narrow, 0) = 45
                 and then DV.Column_Scroll_To_Show ((1, False, 50, 55), Narrow, 40) = 40
                 and then DV.Column_Scroll_To_Show ((1, False, 2, 5), Narrow, 40) = 0,
                 "a match outside the columns shown is scrolled to, back to the start where that shows it");
      end;

      --  A place in a side's text, a tab one byte and up to four cells of it,
      --  and what is selected of the side marked at its cells.
      declare
         package TP renames Guikit.Text_Preview;
         use type TP.Place;

         function Lines (Index : Positive) return String is
           (if Index = 1 then ASCII.HT & "ab" & ASCII.CR & ASCII.LF else "line" & ASCII.LF);

         function At_Cell (Row : Positive; Column : Integer; On_Right : Boolean := False) return TP.Place is
           (DV.Place_At
              (Layout, Rows, Lines'Access, On_Right, 0, 0,
               (if On_Right then Layout.Right_X else Layout.Left_X) + Layout.Gutter_Width + Cell / 2 + Column * Cell,
               Layout.Y + (Row - 1) * LH + 1, LH));
      begin
         Changes.Clear;
         Changes.Append (DV.Change'(1, 2, 1, 1));
         Rows := DV.Rows_Of (3, 2, Changes);
         Layout := DV.Layout_Of (10, 30, 900, 4 * LH + 5, 3, 2, LH);
         Assert (At_Cell (1, 0) = (1, 1) and then At_Cell (1, 1) = (1, 1) and then At_Cell (1, 3) = (1, 2)
                 and then At_Cell (1, 5) = (1, 3) and then At_Cell (1, 40) = (1, 4), "a tab is one place");
         Assert (At_Cell (2, 2, On_Right => True) = (1, 4) and then At_Cell (4, 0) = (3, 5),
                 "a gap is the end of the line above it, and so is what is below the text");
         Rects.Clear;
         DV.Draw (Rects, Tris, Text, 2000, 2000, Layout, Rows, Lines'Access, Lines'Access, Line_Height => LH,
                  Selected => ((1, 2), (2, 3)));
         Assert (Tinted (Guikit.Draw.Syntax_Selection_Color, Layout.Y) = 2
                 and then Tinted (Guikit.Draw.Syntax_Selection_Color, Layout.Y + LH) = 1
                 and then Tinted (Guikit.Draw.Syntax_Selection_Color, Layout.Y + 2 * LH) = 0,
                 "the text to a line's end and that end, then up to where it stops");
         Assert ((for some Command of Rects =>
                    Command.Color = Guikit.Draw.Syntax_Selection_Color and then Command.Width = 2 * Cell
                    and then Command.X = Layout.Left_X + Layout.Gutter_Width + Cell / 2 + 4 * Cell),
                 "past the tab's cells");
      end;

      --  The caller's own search, here for digits, finds both sides' in the
      --  order of the rows.
      declare
         function Left_Text (Index : Positive) return String is (if Index = 1 then "a12b3" else "none");
         function Right_Text (Index : Positive) return String is (if Index = 1 then "7" else "x");

         procedure Digits_From (Content : String; From : Positive; First : out Positive; Last : out Natural) is
            Text : constant String (1 .. Content'Length) := Content;
         begin
            First := From;
            while First <= Text'Last and then Text (First) not in '0' .. '9' loop
               First := First + 1;
            end loop;
            Last := First - 1;
            while Last < Text'Last and then Text (Last + 1) in '0' .. '9' loop
               Last := Last + 1;
            end loop;
         end Digits_From;

         Found : DV.Match_Vectors.Vector;
      begin
         Changes.Clear;
         Found := DV.Find (DV.Rows_Of (2, 2, Changes), Left_Text'Access, Right_Text'Access, Digits_From'Access);
         Assert (Natural (Found.Length) = 3, "every match is found once:" & Found.Length'Image);
         Assert (not Found (1).On_Right and then Found (1).First = 1 and then not Found (2).On_Right
                 and then Found (2).First = 4 and then Found (3).On_Right and then Found (3).First = 0,
                 "left before right, along the row");
      end;
   end Test_Diff_View;

   procedure Test_Text_Preview (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package TP renames Guikit.Text_Preview;
      use Ada.Strings.Unbounded;
      use type Guikit.Draw.Render_Color;
      LH      : constant Positive := 20;
      Cell    : constant Positive := Guikit.Layout.Caret_Advance_Width (LH);
      Width   : constant Natural := 40 * Cell + 2 * Guikit.Layout.Scaled (4, LH);
      Rows    : constant TP.Row_Vectors.Vector := TP.Wrap (30, Preview_Line'Access, Width, LH);
      Joined  : Unbounded_String;
      Rects   : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text    : Guikit.Draw.Text_Command_Vectors.Vector;

      function Drawn (Piece : String; Color : Guikit.Draw.Render_Color; X : Integer := -1) return Boolean is
        (for some Command of Text =>
           To_String (Command.Text) = Piece and then Command.Color = Color and then (X < 0 or else Command.X = X));
   begin
      Assert (TP.Text_Width (Width, LH) = 40 * Cell, "the rows are drawn beside the thumb's room");
      Assert (Length (Rows (2).Text) = 0 and then Rows (2).Line = 2, "an empty line is an empty row");
      for Item of Rows loop
         Assert (Guikit.Utf8.Display_Units (To_String (Item.Text)) <= 40, "a row fits the box");
         if Item.Line = 3 then
            Assert (Item.First = Length (Joined) + 1, "a row knows where in its line it starts");
            Append (Joined, Item.Text);
         end if;
      end loop;
      Assert (To_String (Joined) = Preview_Wide, "the rows of a line, joined, are the line");
      Assert (Element (Rows (3).Text, Length (Rows (3).Text)) = ' ', "a row of words ends after a space");
      Assert (TP.Max_Scroll (Natural (Rows.Length), False, 5 * LH, LH) = Natural (Rows.Length) - 5
              and then TP.Max_Scroll (Natural (Rows.Length), True, 5 * LH, LH) = Natural (Rows.Length) - 4
              and then TP.Max_Scroll (3, False, 5 * LH, LH) = 0,
              "the rows scroll until the last is the box's last, the note counted");

      --  Source: each run in its colour, at its cell.
      TP.Draw (Rects, Text, 2000, 2000, 100, 50, Width, 5 * LH, 30, Preview_Line'Access, "main.adb", Line_Height => LH);
      Assert (Drawn ("procedure", Guikit.Draw.Syntax_Keyword_Color, 100), "a keyword is in its colour");
      Assert (Drawn ("is", Guikit.Draw.Syntax_Keyword_Color, 100 + 15 * Cell), "a later one starts at its cell");
      Assert (Drawn ("-- start", Guikit.Draw.Syntax_Comment_Color), "a comment is muted");
      Assert (Natural (Rects.Length) = 1 and then Rects.First_Element.Y = 50, "more than fits: a thumb, at the top");

      Rects.Clear;
      TP.Draw (Rects, Text, 2000, 2000, 100, 50, Width, 5 * LH, 30, Preview_Line'Access, "main.adb", Line_Height => LH,
               Show_Mark => False);
      Assert (Rects.Is_Empty, "no thumb for a caller that draws a bar of its own");

      --  Scrolled past the end is the end, with the note as the last row.
      Rects.Clear;
      Text.Clear;
      TP.Draw (Rects, Text, 2000, 2000, 100, 50, Width, 5 * LH, 30, Preview_Line'Access, "main.adb",
               Scroll => 9999, Note => "cut here", Line_Height => LH);
      Assert (Drawn ("cut here", Guikit.Draw.Syntax_Comment_Color, 100), "the note is the row after the last");
      Assert (Drawn (" 30", Guikit.Draw.Syntax_Number_Color) or else Drawn ("30", Guikit.Draw.Syntax_Number_Color),
              "the last line is shown above it");
      Assert (not Drawn ("procedure", Guikit.Draw.Syntax_Keyword_Color), "and the first is not");
      Assert (Rects.First_Element.Y + Rects.First_Element.Height = 50 + 5 * LH, "the thumb is at the bottom");

      --  A text file: a row is one plain piece; all fitting, no thumb.
      Rects.Clear;
      Text.Clear;
      TP.Draw (Rects, Text, 2000, 2000, 100, 50, Width, 5 * LH, 1, Preview_Line'Access, "notes.txt", Line_Height => LH);
      Assert (Drawn ("procedure Main is  -- start", Guikit.Draw.Syntax_Text_Color, 100),
              "a text file's row is plain, whole");
      Assert (Rects.Is_Empty, "all of it fits: no thumb");

      --  The lines' numbers: beside the box, right-aligned a cell short of
      --  it, on a line's first row alone; none where they would crowd it.
      Assert (TP.Numbers_Width (30, 40 * Cell, LH) = 3 * Cell
              and then TP.Numbers_Width (1_000, 40 * Cell, LH) = 5 * Cell
              and then TP.Numbers_Width (0, 40 * Cell, LH) = 0 and then TP.Numbers_Width (1_000, 14 * Cell, LH) = 0,
              "the numbers have the room of the last one and a cell");
      Text.Clear;
      TP.Draw (Rects, Text, 2000, 2000, 100, 50, Width, 5 * LH, 30, Preview_Line'Access, "notes.txt",
               Line_Height => LH, Numbers => 3 * Cell);
      Assert (Drawn ("1", Guikit.Draw.Syntax_Comment_Color, 100 - 2 * Cell)
              and then Drawn ("3", Guikit.Draw.Syntax_Comment_Color, 100 - 2 * Cell),
              "a line has its number, an empty one's too");
      Assert ((for all Command of Text =>
                 (if Command.X < 100 then Command.Y in 50 | 50 + LH | 50 + 2 * LH)),
              "a line wrapped has it once");
      Text.Clear;
      TP.Draw (Rects, Text, 2000, 2000, 100, 50, Width, 5 * LH, 30, Preview_Line'Access, "notes.txt",
               Scroll => 9999, Line_Height => LH, Numbers => 3 * Cell);
      Assert (Drawn ("30", Guikit.Draw.Syntax_Comment_Color, 100 - 3 * Cell), "numbers end alike");
      Text.Clear;
      TP.Draw (Rects, Text, 2000, 2000, 100, 50, Width, 5 * LH, 30, Preview_Line'Access, "notes.txt",
               Line_Height => LH, Numbers => 5 * Cell, First_Number => 2_801);
      Assert (Drawn ("2801", Guikit.Draw.Syntax_Comment_Color, 100 - 5 * Cell)
              and then Drawn ("2803", Guikit.Draw.Syntax_Comment_Color, 100 - 5 * Cell),
              "a part of a longer text has the numbers it has there");
      Rects.Clear;

      --  A search: any case, letters outside ASCII included, by the line's
      --  bytes; the matches are marked behind their text, the current one
      --  outlined, and one a line's wrapping cuts is marked on both rows.
      declare
         function Lines (Index : Positive) return String is
           (case Index is
               when 1      => "one TWO one",
               when 2      => "",
               when 3      => "x" & Character'Val (16#C3#) & Character'Val (16#84#) & "One",
               when others => [1 .. 38 => 'a'] & "oneone");
         Found   : constant TP.Match_Vectors.Vector := TP.Find (4, Lines'Access, "oNe");
         Umlaut  : constant TP.Match_Vectors.Vector :=
           TP.Find (4, Lines'Access, Character'Val (16#C3#) & Character'Val (16#A4#) & "o");
         Wrapped : constant TP.Row_Vectors.Vector := TP.Wrap (4, Lines'Access, Width, LH);

         function Marked (At_X, At_Y, W : Natural; Color : Guikit.Draw.Render_Color) return Boolean is
           (for some R of Rects => R.X = At_X and then R.Y = At_Y and then R.Width = W and then R.Color = Color);
         use type TP.Match;
      begin
         Assert (Natural (Found.Length) = 5
                 and then Found (1) = (1, 1, 3) and then Found (2) = (1, 9, 11) and then Found (3) = (3, 4, 6)
                 and then Found (4) = (4, 39, 41) and then Found (5) = (4, 42, 44),
                 "every match, top to bottom, whatever its case");
         Assert (Natural (Umlaut.Length) = 1 and then Umlaut (1) = (3, 2, 4), "a capital A umlaut is a small one");
         Assert (TP.Find (4, Lines'Access, "").Is_Empty and then TP.Find (4, Lines'Access, "zz").Is_Empty,
                 "nothing is found for nothing, or for what is not there");
         Assert (TP.Row_Of (Wrapped, Found (3)) = 3 and then TP.Row_Of (Wrapped, Found (4)) = 4
                 and then TP.Row_Of (Wrapped, Found (5)) = 5, "a match's row is the one it begins on");
         Text.Clear;
         TP.Draw (Rects, Text, 2000, 2000, 100, 50, Width, 5 * LH, 4, Lines'Access, "notes.txt",
                  Line_Height => LH, Matches => Found, Current => 2);
         Assert (Marked (100, 50, 3 * Cell, Guikit.Draw.Syntax_Match_Color)
                 and then Marked (100 + 8 * Cell, 50, 3 * Cell, Guikit.Draw.Syntax_Match_Color)
                 and then Marked (100 + 2 * Cell, 50 + 2 * LH, 3 * Cell, Guikit.Draw.Syntax_Match_Color),
                 "each match is marked at its cells");
         Assert (Marked (100 + 38 * Cell, 50 + 3 * LH, 2 * Cell, Guikit.Draw.Syntax_Match_Color)
                 and then Marked (100, 50 + 4 * LH, Cell, Guikit.Draw.Syntax_Match_Color),
                 "one cut by the wrapping is marked on both its rows");
         Assert (Marked (100 + 8 * Cell, 50, 3 * Cell, Guikit.Draw.Accent_Orange_Color)
                 and then not Marked (100, 50, 3 * Cell, Guikit.Draw.Accent_Orange_Color),
                 "the current one alone is outlined");

         --  A selection from line 1 on into line 4: to each row's end, half a
         --  cell for the end of a line, and up to where it stops.
         Rects.Clear;
         TP.Draw (Rects, Text, 2000, 2000, 100, 50, Width, 5 * LH, 4, Lines'Access, "notes.txt",
                  Line_Height => LH, Selected => ((1, 9), (4, 3)));
         Assert (Marked (100 + 8 * Cell, 50, (Lines (1)'Length - 8) * Cell, Guikit.Draw.Syntax_Selection_Color)
                 and then Marked (100 + Lines (1)'Length * Cell, 50, Cell / 2, Guikit.Draw.Syntax_Selection_Color)
                 and then Marked (100, 50 + 3 * LH, 2 * Cell, Guikit.Draw.Syntax_Selection_Color)
                 and then not (for some R of Rects => R.Y > 50 + 3 * LH
                    and then R.Color = Guikit.Draw.Syntax_Selection_Color),
                 "what is selected is marked, and no more");
      end;

      --  Where a pointer is, what a double click chooses, and the text copied.
      declare
         Long : constant String := [1 .. 50 => 'x'];

         function Lines (Index : Positive) return String is
           (case Index is when 1 => "one two_3, four", when 2 => "", when others => Long);

         function At_Point (X, Y : Integer; Scroll : Natural := 0; Name : String := "notes.txt") return TP.Place is
           (TP.Place_At (3, Lines'Access, Name, X, Y, Width, 3 * LH, Scroll, Has_Note => False, Line_Height => LH));
         use type TP.Place;
         use type TP.Selection;

         function Word (Byte : Positive) return String is
           (TP.Selected_Text (1, Lines'Access, TP.Word_At (Lines (1), Byte)));
      begin
         Assert (At_Point (0, 0) = (1, 1) and then At_Point (4 * Cell + 1, LH / 2) = (1, 5)
                 and then At_Point (5 * Cell - 1, LH / 2) = (1, 6), "the place nearest the pointer");
         Assert (At_Point (4 * Cell + 1, 0, Name => "a.adb") = (1, 5)
                 and then At_Point (5 * Cell - 1, 0, Name => "a.adb") = (1, 6), "in a source as in a plain text");
         Assert (At_Point (-9, -9) = (1, 1) and then At_Point (30 * Cell, 0) = (1, Lines (1)'Length + 1)
                 and then At_Point (30 * Cell, LH) = (2, 1), "held to the text beside it");
         Assert (At_Point (2 * Cell, 9 * LH, Scroll => 9) = (3, 43), "a wrapped row knows its place in the line");
         Assert (Word (1) = "one" and then Word (4) = "one" and then Word (7) = "two_3" and then Word (11) = " "
                 and then Word (99) = "four" and then TP.Word_At ("", 1) = TP.No_Selection,
                 "a word is its letters, digits and underscores");
         Assert (TP.Selected_Text (3, Lines'Access, ((1, 5), (3, 3)), "|") = "two_3, four||xx",
                 "a selection is copied line by line");
         Assert (TP.Selected_Text (3, Lines'Access, ((3, 1), (3, 51))) = Long, "a wrapped line is one line");
      end;
      --  Without a syntax theme the preview's colours are the palette's; with
      --  one they are the scheme's own, whatever the palette, and readable.
      declare
         use Guikit.Draw;
         use type Guikit.Draw.Palette_Color;
         Before : constant Natural := Palette_Version;

         function Light (Channel : Float) return Float is
           (if Channel <= 0.03928 then Channel / 12.92
            else Ada.Numerics.Elementary_Functions."**" ((Channel + 0.055) / 1.055, 2.4));
         function Luminance (Role : Render_Color) return Float is
           (0.2126 * Light (Color_For (Role).R) + 0.7152 * Light (Color_For (Role).G)
            + 0.0722 * Light (Color_For (Role).B));
         function Contrast (One, Other : Render_Color) return Float is
           ((Float'Max (Luminance (One), Luminance (Other)) + 0.05)
            / (Float'Min (Luminance (One), Luminance (Other)) + 0.05));
      begin
         Use_Syntax_Theme (Application_Colors);
         Assert (Palette_Version = Before, "the theme in use put in use again changes nothing");
         Assert (Color_For (Syntax_Keyword_Color, Theme_Light) = Color_For (Accent_Blue_Color, Theme_Light)
                 and then Color_For (Syntax_Background_Color) = Color_For (Pane_Color),
                 "no syntax theme: the palette's colours");
         for Theme in Syntax_Theme range Solarized_Dark .. Syntax_Theme'Last loop
            Use_Syntax_Theme (Theme);
            Assert (Color_For (Syntax_Text_Color, Theme_Dark) = Color_For (Syntax_Text_Color, Theme_Light),
                    Theme'Image & " is the same in every palette");
            Assert (Contrast (Syntax_Text_Color, Syntax_Background_Color) >= 4.0
                    and then Contrast (Syntax_Text_Color, Syntax_Selection_Color) >= 3.0
                    and then Contrast (Syntax_Text_Color, Syntax_Match_Color) >= 2.8,
                    Theme'Image & ": text is readable, selected and found too"
                    & Contrast (Syntax_Text_Color, Syntax_Selection_Color)'Image
                    & Contrast (Syntax_Text_Color, Syntax_Match_Color)'Image);
            for Role in Syntax_Keyword_Color .. Syntax_Caution_Color loop
               Assert (Contrast (Role, Syntax_Background_Color) >= 2.3, Theme'Image & ": " & Role'Image & " is seen");
            end loop;
         end loop;
         Use_Syntax_Theme (Application_Colors);
         Assert (Palette_Version /= Before, "a renderer is told");
      end;

      --  Lines shared with the rows they wrap to: as the rows worked out anew.
      declare
         Lines : Guikit.Text_Lines.List;
         Other : Guikit.Text_Lines.List;
         Anew, Kept : Guikit.Draw.Text_Command_Vectors.Vector;
         use type Guikit.Draw.Text_Command_Vectors.Vector;
         use type Guikit.Text_Lines.List;

         function Line (Index : Positive) return String is (To_String (Lines (Index)));
      begin
         for Index in 1 .. 30 loop
            Lines.Append (To_Unbounded_String (Preview_Line (Index)));
         end loop;
         for Columns in 20 .. 40 loop
            declare
               Wide : constant Natural := Columns * Cell;
            begin
               Assert (TP.Row_Count (30, Line'Access, Wide, LH, Lines.Rows)
                       = Natural (TP.Wrap (30, Line'Access, Wide, LH).Length), "the kept rows are the width's");
               for Scroll in 0 .. 9 loop
                  Anew.Clear;
                  Kept.Clear;
                  TP.Draw (Rects, Anew, 2000, 2000, 100, 50, Wide, 5 * LH, 30, Line'Access, "a.adb", Scroll,
                           Line_Height => LH);
                  TP.Draw (Rects, Kept, 2000, 2000, 100, 50, Wide, 5 * LH, 30, Line'Access, "a.adb", Scroll,
                           Line_Height => LH, Kept => Lines.Rows);
                  Assert (Anew = Kept, "and draw the same");
               end loop;
            end;
         end loop;
         Other := Lines;
         Assert (Other = Lines and then TP."=" (Other.Rows, Lines.Rows), "a copy shares the lines and their rows");
         Other.Append (To_Unbounded_String ("more"));
         Assert (Other.Length = 31 and then Lines.Length = 30 and then Other /= Lines, "until it is added to");
         Other.Clear;
         Assert (Other.Is_Empty and then Lines.Length = 30, "a cleared one leaves the other");
      end;
   end Test_Text_Preview;

   function Test_Word (Catalogue_Key : String) return String is ("<" & Catalogue_Key & ">");

   procedure Test_Shortcut_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package SN renames Guikit.Input.Shortcut_Names;
      Ctrl_Shift : Modifier_Set := No_Modifiers;
   begin
      Ctrl_Shift (Control_Key) := True;
      Ctrl_Shift (Shift_Key) := True;
      Assert (SN.Key_Token (Key_Page_Up) = "pageup" and then SN.Key_Token (Key_A) = "a"
              and then SN.Key_Token (Key_Unknown) = "", "tokens are lower case without separators");
      Assert (SN.Display_Text (Key_N, Ctrl_Shift, Test_Word'Access) = "<key.modifier.control>+<key.modifier.shift>+N",
              "modifiers come first in their order, a letter as printed: "
              & SN.Display_Text (Key_N, Ctrl_Shift, Test_Word'Access));
      Assert (SN.Display_Text (Key_F5, No_Modifiers, Test_Word'Access) = "F5", "a function key is named plainly");
      Assert (SN.Display_Text (Key_Return, No_Modifiers, Test_Word'Access) = "<key.name.return>",
              "a named key takes the app's word");
      Assert (SN.Display_Text (Key_Minus, No_Modifiers, Test_Word'Access) = "-", "minus is its sign");
      Assert (SN.Display_Text (Key_Unknown, Ctrl_Shift, Test_Word'Access) = "", "no key, no shortcut");
   end Test_Shortcut_Names;

end Guikit_Suite.Input;
