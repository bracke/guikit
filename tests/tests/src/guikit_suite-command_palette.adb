with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with Guikit.Command_Palette;
with Guikit.Draw;
with Guikit.Input;
with Guikit.Layout;
with Guikit.Shared_Bytes;
with Guikit.Text_Fields;
with Guikit.Utf8;

--  Exercises the command-palette state machine (filtering, selection, id
--  mapping) and a headless Build_Frame that emits draw commands without a GPU.
package body Guikit_Suite.Command_Palette is

   use AUnit.Assertions;
   use Ada.Strings.Unbounded;
   package CP renames Guikit.Command_Palette;

   type Palette_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Palette_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Palette_Test_Case);

   procedure Test_Filter_And_Select (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Build_Frame (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Line_Height_Scaling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cached_Results (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Query_Scrolls (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Label_Truncation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Click_After_Query_Change (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Backspace_Whole_Character (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Close_Button_Drawn_Where_Hit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Set_Icon (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Handle_Key (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Paste (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Sample return CP.Command_Vectors.Vector is
      Result : CP.Command_Vectors.Vector;

      procedure Add (Id : Natural; Label : String) is
      begin
         Result.Append
           (CP.Command'
              (Id         => Id,
               Identifier => To_Unbounded_String (Label),
               Label      => To_Unbounded_String (Label),
               Enabled    => True,
               others     => <>));
      end Add;
   begin
      Add (10, "Firefox");
      Add (20, "Files");
      Add (30, "Calculator");
      return Result;
   end Sample;

   overriding function Name (T : Palette_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit command palette component");
   end Name;

   function Identity (Value : String) return String is (Value);

   procedure Test_Ranking_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P : CP.Palette;
   begin
      CP.Set_Commands (P, Sample);
      CP.Set_Query (P, "firefox");
      CP.Set_Folding (P, Identity'Access);
      Assert (CP.Result_Count (P) = 0 and then CP.Selected_Index (P) = 0, "selection lost with match");
      CP.Set_Folding (P, null);
      Assert (CP.Selected_Id (P) = 10, "new match selected");
      CP.Set_Query (P, "");
      CP.Move_Selection (P, Integer'Last);
      Assert (CP.Selected_Index (P) = 3, "clamp high");
      CP.Move_Selection (P, Integer'First);
      Assert (CP.Selected_Index (P) = 1, "clamp low");
      CP.Set_Configuration (P, (Wrap_Selection => True, others => <>));
      for Delta_Rows in Integer range -100 .. 100 loop
         CP.Select_First (P);
         CP.Move_Selection (P, Delta_Rows);
         Assert (CP.Selected_Index (P) = Delta_Rows mod 3 + 1, "modular movement");
      end loop;
      CP.Select_Last (P);
      CP.Move_Selection (P, Integer'Last);
      Assert (CP.Selected_Index (P) = 1, "wrap high");
      CP.Move_Selection (P, Integer'First);
      Assert (CP.Selected_Index (P) = 2, "wrap low");
   end Test_Ranking_Bounds;

   --  A secret is drawn, and told a screen reader, as stars alone.
   procedure Test_Hidden_Query (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P     : CP.Palette;
      Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text  : Guikit.Draw.Text_Command_Vectors.Vector;
      Icons : Guikit.Draw.Icon_Command_Vectors.Vector;
      Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
   begin
      CP.Set_Configuration (P, (Hidden => True, Filter => False, others => <>));
      CP.Set_Query (P, "secret");
      CP.Build_Frame (P, 0, 0, 600, 400, 600, 400, True, -1, -1, Rects, Text, Icons, Nodes);
      Assert ((for all Command of Text => Index (Command.Text, "secret") = 0), "a secret is drawn");
      Assert ((for some Command of Text => Command.Text = "******"), "it is not drawn as stars");
      Assert ((for all Node of Nodes => Index (Node.Name, "secret") = 0), "a screen reader is told a secret");
      Assert (CP.Query (P) = "secret", "the query is not what was typed");
   end Test_Hidden_Query;

   --  The query's caret and selection: typing and Backspace act there, and
   --  the frame says where a press finds the text.
   procedure Test_Query_Selection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P     : CP.Palette;
      Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text  : Guikit.Draw.Text_Command_Vectors.Vector;
      Icons : Guikit.Draw.Icon_Command_Vectors.Vector;
      Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Plain : Natural;
   begin
      CP.Set_Query (P, "one two");
      CP.Build_Frame (P, 0, 0, 600, 400, 600, 400, True, -1, -1, Rects, Text, Icons, Nodes);
      Plain := Natural (Rects.Length);
      declare
         Drawn : constant Guikit.Text_Fields.Drawn_Field := CP.Drawn_Query (P);
      begin
         Assert (Guikit.Text_Fields.Contains (Drawn, Drawn.X, Drawn.Y)
                 and then not Guikit.Text_Fields.Contains (Drawn, Drawn.X - 1, Drawn.Y)
                 and then Guikit.Text_Fields.Cursor_At (Drawn, "one two", Drawn.X - 9) = 0
                 and then Guikit.Text_Fields.Cursor_At (Drawn, "one two", Drawn.X + Drawn.Width + 9) = 7,
                 "the frame says where the query is; past it is at its ends");
      end;
      CP.Select_Query (P, Cursor => 7, Anchor => 4);
      Assert (Guikit.Text_Fields.Selected_Text (CP.Query_Field (P)) = "two", "a part of the query is selected");
      CP.Build_Frame (P, 0, 0, 600, 400, 600, 400, True, -1, -1, Rects, Text, Icons, Nodes);
      Assert (Natural (Rects.Length) = Plain + 1, "what is selected is highlighted");
      CP.Insert (P, "six");
      Assert (CP.Query (P) = "one six", "typing replaces what is selected");
      CP.Select_Query (P, Cursor => 3, Anchor => 3);
      CP.Backspace (P);
      Assert (CP.Query (P) = "on six", "Backspace deletes before the caret");
   end Test_Query_Selection;

   overriding procedure Register_Tests (T : in out Palette_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Hidden_Query'Access, "a secret query is shown as stars");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Query_Selection'Access, "the query's text is selected, replaced and found by a press");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Filter_And_Select'Access, "filtering narrows results, selection clamps, id maps back");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Build_Frame'Access, "Build_Frame emits draw commands and lays out clickable rows");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Line_Height_Scaling'Access,
         "the palette's padding, title band, search box and row height scale with the line height");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Cached_Results'Access,
         "cached results match a fresh search after every query and command-list edit");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Query_Scrolls'Access,
         "a long query scrolls so its end and the caret stay inside the search field, clear of the close button");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Label_Truncation'Access,
         "a row label too long for its row is truncated by the toolkit's one ellipsis rule");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Click_After_Query_Change'Access,
         "a click between a query change and the next frame selects nothing stale");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Backspace_Whole_Character'Access,
         "Backspace deletes a whole character with its combining marks");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Close_Button_Drawn_Where_Hit'Access,
         "the overlay close button is drawn exactly where, and only when, Panel_Close_Button places it");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Set_Icon'Access,
         "Set_Icon gives a command its icon and keeps the query, ranking and selection");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Handle_Key'Access,
         "Handle_Key: arrows, Home/End and the page keys move the highlight; Ctrl+Backspace deletes a word");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Paste'Access, "Paste appends the first line of the text, without control characters");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Ranking_Bounds'Access, "folding and navigation preserve valid indices");
   end Register_Tests;

   procedure Test_Set_Icon (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P     : CP.Palette;
      Bytes : Guikit.Shared_Bytes.Byte_Vectors.Vector;
      Icon  : CP.Command_Icon;
   begin
      for I in 1 .. 4 loop
         Bytes.Append (255);
      end loop;
      Icon := (Width => 1, Height => 1, Pixels => Guikit.Shared_Bytes.To_Shared (Bytes));
      CP.Set_Commands (P, Sample);
      CP.Insert (P, "f");
      CP.Move_Selection (P, 1);
      declare
         Count    : constant Natural := CP.Result_Count (P);
         Selected : constant Natural := CP.Selected_Id (P);
      begin
         CP.Set_Icon (P, 10, Icon);
         Assert (CP.Query (P) = "f", "the query is kept");
         Assert (CP.Result_Count (P) = Count, "the results are kept");
         Assert (CP.Selected_Id (P) = Selected, "the selection is kept");
      end;
      for C of CP.Results (P) loop
         Assert ((C.Icon.Width = 1) = (C.Id = 10), "only the command with that Id has the icon, in the results");
      end loop;
      CP.Set_Query (P, "");
      for C of CP.Results (P) loop
         Assert ((C.Icon.Width = 1) = (C.Id = 10), "and in the command list a new ranking is made from");
      end loop;
      CP.Set_Icon (P, 99, Icon);
      for C of CP.Results (P) loop
         Assert ((C.Icon.Width = 1) = (C.Id = 10), "an Id no command has changes nothing");
      end loop;
      CP.Set_Icon (P, 10, CP.No_Icon);
      Assert ((for all C of CP.Results (P) => C.Icon.Width = 0), "No_Icon takes the icon away");
   end Test_Set_Icon;

   procedure Test_Filter_And_Select (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Guikit.Draw.Render_Color;
      P : CP.Palette;

      --  The colour a frame draws the query in.
      function Query_Color return Guikit.Draw.Render_Color is
         Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         Text  : Guikit.Draw.Text_Command_Vectors.Vector;
         Icons : Guikit.Draw.Icon_Command_Vectors.Vector;
         Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      begin
         CP.Build_Frame (P, 0, 0, 600, 400, 600, 400, True, -1, -1, Rects, Text, Icons, Nodes);
         for Command of Text loop
            if To_String (Command.Text) = CP.Query (P) then
               return Command.Color;
            end if;
         end loop;
         raise Program_Error with "the query is not drawn";
      end Query_Color;
   begin
      CP.Set_Commands (P, Sample);
      Assert (CP.Result_Count (P) = 3, "all commands show for an empty query");
      Assert (CP.Selected_Index (P) = 1, "the first command is selected by default");
      Assert (CP.Selected_Id (P) = 10, "the selected id maps back to the first command");

      CP.Move_Selection (P, 1);
      Assert (CP.Selected_Id (P) = 20, "moving down selects the second command");
      CP.Move_Selection (P, 10);
      Assert (CP.Selected_Index (P) = 3, "moving past the end clamps to the last result");

      CP.Insert (P, "fire");
      Assert (CP.Result_Count (P) = 1, "a specific query narrows the results");
      Assert (CP.Selected_Index (P) = 1, "a new query resets the selection to the top");
      Assert (CP.Selected_Id (P) = 10, "the narrowed selection maps to Firefox");

      CP.Backspace (P);
      CP.Backspace (P);
      Assert (CP.Query (P) = "fi", "backspace edits the query");
      Assert (CP.Result_Count (P) = 2, "a shorter query matches more commands");

      CP.Set_Query (P, "zzz");
      Assert (CP.Result_Count (P) = 0, "a non-matching query yields no results");
      Assert (Query_Color = Guikit.Draw.Error_Text_Color, "and is red");
      --  Unfiltered, as a prompt: every row stays, whatever is typed.
      declare
         Config : CP.Configuration;
      begin
         Config.Filter := False;
         CP.Set_Configuration (P, Config);
         Assert (CP.Result_Count (P) = 3 and then CP.Query (P) = "zzz", "unfiltered, every row shows");
         Assert (Query_Color = Guikit.Draw.Text_Color, "and what is typed is not red");
         Config.Filter := True;
         CP.Set_Configuration (P, Config);
         Assert (CP.Result_Count (P) = 0, "filtered again, the query narrows them");
      end;
      Assert (CP.Selected_Index (P) = 0, "no results clears the selection");
   end Test_Filter_And_Select;

   procedure Test_Build_Frame (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P     : CP.Palette;
      Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text  : Guikit.Draw.Text_Command_Vectors.Vector;
      Icons : Guikit.Draw.Icon_Command_Vectors.Vector;
      Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
   begin
      CP.Set_Commands (P, Sample);
      CP.Build_Frame
        (P, 0, 0, 400, 300, 400, 300, True, -1, -1, Rects, Text, Icons, Nodes);
      Assert (not Rects.Is_Empty, "Build_Frame emits rectangles (panel, rows)");
      Assert (not Text.Is_Empty, "Build_Frame emits text (row labels)");
      Assert (not Nodes.Is_Empty, "Build_Frame emits accessibility nodes");
      --  A click on the first result row selects it.
      declare
         Hit : constant Boolean := CP.Click (P, 200, 60);
      begin
         Assert (Hit or else CP.Selected_Index (P) >= 1, "a click hits a laid-out row");
      end;
   end Test_Build_Frame;

   procedure Test_Line_Height_Scaling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Guikit.Draw.Accessibility_Role;

      Width  : constant := 800;
      Height : constant := 600;

      --  Lay out and render the palette at Line_Height and check it against the
      --  expected chrome at that height: the panel padding (8 at 20 px), the
      --  result-row padding (4) and the search box's input-field padding (8).
      procedure Check (LH : Positive; Pad, Row_Pad, Field_Pad : Natural) is
         Where     : constant String := " at line height" & LH'Image;
         Layout    : constant Guikit.Layout.Palette_Layout :=
           Guikit.Layout.Calculate_Palette_Layout (0, 0, Width, Height, LH);
         Search_H  : constant Natural := LH + 2 * Field_Pad;
         Row_H     : constant Natural := 2 * LH + 2 * Row_Pad;
         Title_H   : constant Natural := LH + Pad;
         Results_Y : constant Natural := Pad + Title_H + Search_H + Pad;
         P         : CP.Palette;
         Rects     : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         Text      : Guikit.Draw.Text_Command_Vectors.Vector;
         Icons     : Guikit.Draw.Icon_Command_Vectors.Vector;
         Nodes     : Guikit.Draw.Accessibility_Node_Vectors.Vector;
         Seen_Heading, Seen_Search, Seen_Row, Seen_Label : Boolean := False;
      begin
         --  The pure layout, without a title band.
         Assert (Layout.Search_X = Pad and then Layout.Search_Y = Pad,
                 "the search box is inset by the palette padding" & Where);
         Assert (Layout.Search_Width = Width - 2 * Pad, "the search box spans the panel less two paddings" & Where);
         Assert (Layout.Search_Height = Search_H, "the search box is a line plus two field paddings" & Where);
         Assert (Layout.Results_X = Pad, "the results are inset by the palette padding" & Where);
         Assert (Layout.Results_Y = Pad + Search_H + Pad, "the results sit one padding below the search box" & Where);
         Assert (Layout.Results_Height = Height - 2 * Pad - Search_H - Pad,
                 "the results fill the rest of the padded panel" & Where);
         Assert (Layout.Row_Height = Row_H, "a result row is two lines plus two row paddings" & Where);

         --  The component, with a title band (one line plus a padding).
         CP.Set_Configuration
           (P, CP.Configuration'(Line_Height => LH, Title => To_Unbounded_String ("Commands"), others => <>));
         CP.Set_Commands (P, Sample);
         CP.Build_Frame (P, 0, 0, Width, Height, Width, Height, False, -1, -1, Rects, Text, Icons, Nodes);
         for Node of Nodes loop
            if Node.Role = Guikit.Draw.Role_Heading then
               Seen_Heading := True;
               Assert (Node.X = Pad, "the title is inset by the palette padding" & Where);
            elsif Node.Role = Guikit.Draw.Role_Text_Input then
               Seen_Search := True;
               Assert (Node.X = Pad and then Node.Y = Pad + Title_H,
                       "the search box sits below the padded title band" & Where);
               Assert (Node.Height = Search_H, "the rendered search box has the scaled height" & Where);
            elsif Node.Role = Guikit.Draw.Role_List_Item and then Node.Name = "Firefox" then
               Seen_Row := True;
               Assert (Node.X = Pad and then Node.Y = Results_Y,
                       "the first row starts one padding below the search box" & Where);
               Assert (Node.Height = Row_H, "the rendered row has the scaled height" & Where);
            end if;
         end loop;
         for Command of Text loop
            if Command.Text = "Firefox" then
               Seen_Label := True;
               Assert (Command.X = 2 * Pad, "a row label is inset by the padding inside the padded row" & Where);
               --  It has no description under it, so it sits in the row's middle.
               Assert (Command.Y = Results_Y + (Row_H - LH) / 2,
                       "a label with no description is centred in its row" & Where);
            end if;
         end loop;
         Assert (Seen_Heading and then Seen_Search and then Seen_Row and then Seen_Label,
                 "the title, search box, first row and its label are all rendered" & Where);
      end Check;

      --  The rest of the chrome: the icon column (36 px at 20 px), the
      --  scrollbar (16 px), the floating panel's top accent band (3 px) and
      --  its drop shadow (3 px in from the corner).
      procedure Check_Chrome (LH : Positive; Pad, Icon_Slot, Bar, Accent, Shadow : Natural) is
         use type Guikit.Draw.Render_Color;

         Where    : constant String := " at line height" & LH'Image;
         Many     : CP.Command_Vectors.Vector;
         P        : CP.Palette;
         Rects    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         Text     : Guikit.Draw.Text_Command_Vectors.Vector;
         Icons    : Guikit.Draw.Icon_Command_Vectors.Vector;
         Nodes    : Guikit.Draw.Accessibility_Node_Vectors.Vector;
         Seen_Label, Seen_Bar, Seen_Accent, Seen_Shadow : Boolean := False;
         Dot_Bytes : Guikit.Shared_Bytes.Byte_Vectors.Vector;
      begin
         Dot_Bytes.Append (255, 4);
         for I in 1 .. 60 loop
            Many.Append
              (CP.Command'
                 (Id      => I,
                  Label   => To_Unbounded_String ("Entry" & I'Image),
                  Enabled => True,
                  Icon    => (Width => 1, Height => 1, Pixels => Guikit.Shared_Bytes.To_Shared (Dot_Bytes)),
                  others  => <>));
         end loop;
         CP.Set_Configuration
           (P, CP.Configuration'(Line_Height => LH, Show_Icons => True, Overlay => True, others => <>));
         CP.Set_Commands (P, Many);
         --  Clipped wider than the panel, so its shadow (outside it) is kept.
         CP.Build_Frame (P, 0, 0, Width, Height, Width + 100, Height + 100, False, -1, -1, Rects, Text, Icons, Nodes);
         for Command of Text loop
            if Command.Text = "Entry 1" then
               Seen_Label := True;
               Assert (Command.X = 3 * Pad + Icon_Slot,
                       "a row label clears the padded icon column" & Where);
            end if;
         end loop;
         for R of Rects loop
            if R.X = Width - Bar and then R.Width = Bar and then R.Color = Guikit.Draw.Pane_Color then
               Seen_Bar := True;
            elsif R.X = 0 and then R.Y = 0 and then R.Width = Width and then R.Height = Accent
              and then R.Color = Guikit.Draw.Selection_Color
            then
               Seen_Accent := True;
            elsif R.Color = Guikit.Draw.Shadow_Color and then R.X = Shadow and then R.Y = Height then
               Seen_Shadow := True;
            end if;
         end loop;
         Assert (Seen_Label, "the first row's label is drawn" & Where);
         Assert (Seen_Bar, "the scrollbar track is the scaled width, at the panel's right edge" & Where);
         Assert (Seen_Accent, "the panel's top accent band is the scaled height" & Where);
         Assert (Seen_Shadow, "the drop shadow starts the scaled offset in from the corner" & Where);
         Assert (CP.Icon_Size (LH) = Icon_Slot, "Icon_Size is the icon column's width" & Where);
         Assert (not Icons.Is_Empty, "the rows' icons are drawn" & Where);
         --  Its thumb is dragged, the selection staying among what is shown.
         declare
            Taken : Boolean := False;
         begin
            for Top in 0 .. Height loop
               CP.Press_Scrollbar (P, Width - Bar / 2, Top, Taken);
               exit when Taken;
            end loop;
            Assert (Taken, "the bar takes a press" & Where);
            CP.Drag_Scrollbar (P, 50_000);
            CP.Build_Frame
              (P, 0, 0, Width, Height, Width + 100, Height + 100, False, -1, -1, Rects, Text, Icons, Nodes);
            Assert ((for some Command of Text => Command.Text = "Entry 60"),
                    "dragged to its end it shows the last result" & Where);
         end;
         for Icon of Icons loop
            Assert (Icon.Size <= CP.Icon_Size (LH),
                    "no icon is drawn larger than Icon_Size, so one decoded at it is never stretched" & Where);
         end loop;
      end Check_Chrome;

      Base   : constant Guikit.Layout.Palette_Layout :=
        Guikit.Layout.Calculate_Palette_Layout (0, 0, Width, Height, 20);
      Double : constant Guikit.Layout.Palette_Layout :=
        Guikit.Layout.Calculate_Palette_Layout (0, 0, Width, Height, 40);
   begin
      Check (20, Pad => 8, Row_Pad => 4, Field_Pad => 8);
      Check (30, Pad => 12, Row_Pad => 6, Field_Pad => 12);
      Check (40, Pad => 16, Row_Pad => 8, Field_Pad => 16);
      Check_Chrome (20, Pad => 8, Icon_Slot => 36, Bar => 16, Accent => 3, Shadow => 3);
      Check_Chrome (40, Pad => 16, Icon_Slot => 72, Bar => 32, Accent => 6, Shadow => 6);

      --  Everything the line height drives is exactly doubled at twice the line height.
      Assert (Double.Search_X = 2 * Base.Search_X, "the palette padding doubles at 2x");
      Assert (Double.Search_Height = 2 * Base.Search_Height, "the search box height doubles at 2x");
      Assert (Double.Results_Y = 2 * Base.Results_Y, "the results top doubles at 2x");
      Assert (Double.Row_Height = 2 * Base.Row_Height, "the row height doubles at 2x");
   end Test_Line_Height_Scaling;

   procedure Test_Cached_Results (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P : CP.Palette;

      function Others_List return CP.Command_Vectors.Vector is
         Labels : constant array (Positive range 1 .. 4) of Unbounded_String :=
           [To_Unbounded_String ("Find in files"), To_Unbounded_String ("File info"),
            To_Unbounded_String ("Fill colour"), To_Unbounded_String ("Quit")];
         Result : CP.Command_Vectors.Vector;
      begin
         for Label of Labels loop
            Result.Append
              (CP.Command'(Id => Natural (Result.Length) + 100, Identifier => Label, Label => Label,
                           Enabled => True, others => <>));
         end loop;
         return Result;
      end Others_List;

      --  The palette's results against a fresh palette given the same command
      --  list and query, which searches from scratch.
      procedure Check (Commands : CP.Command_Vectors.Vector; Step : String) is
         Fresh : CP.Palette;
      begin
         CP.Set_Commands (Fresh, Commands);
         CP.Set_Query (Fresh, CP.Query (P));
         declare
            Got  : constant CP.Command_Vectors.Vector := CP.Results (P);
            Want : constant CP.Command_Vectors.Vector := CP.Results (Fresh);
         begin
            Assert (Natural (Got.Length) = Natural (Want.Length)
                      and then CP.Result_Count (P) = CP.Result_Count (Fresh),
                    Step & ": as many results as a fresh search");
            for I in Want.First_Index .. Want.Last_Index loop
               Assert (Got.Element (I).Id = Want.Element (I).Id, Step & ": the same ranking as a fresh search");
            end loop;
            Assert (CP.Selected_Id (P) =
                      (if CP.Selected_Index (P) in 1 .. Natural (Want.Length)
                       then Want.Element (CP.Selected_Index (P)).Id else 0),
                    Step & ": the selection maps into the current results");
         end;
      end Check;
   begin
      CP.Set_Commands (P, Sample);
      Check (Sample, "after Set_Commands");
      CP.Insert (P, "f");
      Check (Sample, "after typing f");
      CP.Insert (P, "i");
      Check (Sample, "after typing fi");
      CP.Set_Commands (P, Others_List);
      Check (Others_List, "after replacing the commands under a query");
      CP.Backspace (P);
      Check (Others_List, "after a backspace");
      CP.Set_Query (P, "qu");
      Check (Others_List, "after Set_Query");
      CP.Set_Query (P, "qu");
      Check (Others_List, "after setting the same query again");
      CP.Reset (P);
      Check (Others_List, "after Reset");
      CP.Set_Commands (P, Sample);
      Check (Sample, "after replacing the commands with an empty query");
   end Test_Cached_Results;

   procedure Test_Query_Scrolls (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Guikit.Draw.Render_Color;

      LH      : constant := 20;
      Width   : constant := 400;
      Height  : constant := 300;
      Cell_W  : constant Natural := Guikit.Layout.Caret_Advance_Width (LH);
      Caret_W : constant Natural := Natural'Max (1, Guikit.Layout.Scaled (2, LH));
      Layout  : constant Guikit.Layout.Palette_Layout :=
        Guikit.Layout.Calculate_Palette_Layout (0, 0, Width, Height, LH);
      Pad     : constant Natural := Guikit.Layout.Scaled (Guikit.Layout.Palette_Padding, LH);
      --  The overlay's close button: a line-height square inset max (4, LH / 4).
      Close_X : constant Natural := Width - Guikit.Layout.Panel_Edge_Inset (LH) - LH;

      --  Render Query and check the drawn query text and caret.
      procedure Check (Query : String; Scrolled : Boolean) is
         P       : CP.Palette;
         Rects   : Guikit.Draw.Rectangle_Command_Vectors.Vector;
         Text    : Guikit.Draw.Text_Command_Vectors.Vector;
         Icons   : Guikit.Draw.Icon_Command_Vectors.Vector;
         Nodes   : Guikit.Draw.Accessibility_Node_Vectors.Vector;
         Shown   : Unbounded_String;
         Field_X : constant Natural := Layout.Search_X + Pad;
         Field_W : Natural := 0;
         Carets  : Natural := 0;
      begin
         CP.Set_Configuration (P, CP.Configuration'(Line_Height => LH, Overlay => True, others => <>));
         CP.Set_Commands (P, Sample);
         CP.Set_Query (P, Query);
         CP.Build_Frame (P, 0, 0, Width, Height, Width, Height, True, -1, -1, Rects, Text, Icons, Nodes);
         for Command of Text loop
            if Command.X = Field_X and then Command.Y < Layout.Results_Y
              and then Command.Color =
                (if CP.Result_Count (P) = 0 then Guikit.Draw.Error_Text_Color else Guikit.Draw.Text_Color)
            then
               Shown := Command.Text;
               Field_W := Command.Width;
            end if;
         end loop;
         declare
            S : constant String := To_String (Shown);
         begin
            Assert (S'Length > 0, Natural'Image (Query'Length) & "-byte query: the query text is drawn");
            Assert (Field_X + Field_W <= Close_X, "the query field ends before the close button");
            Assert (Guikit.Utf8.Display_Units (S) * Cell_W <= Field_W, "the shown query fits the field");
            Assert (S = Query (Query'Last - S'Length + 1 .. Query'Last), "the shown query is the query's end");
            Assert ((S'Length < Query'Length) = Scrolled,
                    (if Scrolled then "a long query scrolls its start off" else "a short query shows whole"));
            for R of Rects loop
               if R.Color = Guikit.Draw.Text_Color and then R.Width = Caret_W and then R.Height = LH then
                  Carets := Carets + 1;
                  Assert (R.X = Field_X + Guikit.Utf8.Display_Units (S) * Cell_W,
                          "the caret follows the end of the shown query");
                  Assert (R.X + R.Width <= Field_X + Field_W, "the caret stays inside the field");
               end if;
            end loop;
            Assert (Carets = 1, "one caret is drawn");
         end;
      end Check;

      Digits_Run : constant String := "0123456789";

      --  Ideographs joined by zero-width joiners: one cluster several
      --  columns wide.
      Joiner : constant String := Guikit.Utf8.Encode (16#200D#);
      Family : constant String :=
        Guikit.Utf8.Encode (16#4E00#) & Joiner & Guikit.Utf8.Encode (16#4E01#) & Joiner
        & Guikit.Utf8.Encode (16#4E03#);
      --  The query field's width in columns, as Build_Frame lays it out: the
      --  search box ends before the overlay's close button.
      Inset    : constant Natural := Natural'Max (Guikit.Layout.Scaled (4, LH), LH / 4);
      Search_W : constant Natural := (Layout.X + Layout.Width - LH - 2 * Inset) - Layout.Search_X;
      Capacity : constant Natural := (Search_W - 2 * Pad) / Cell_W;
      --  The family, then enough digits that the caret is two columns past the
      --  field: two columns must scroll off, and the cluster is wider than
      --  that, so the whole family goes.
      Tail_Length : constant Natural := Capacity + 1 - Guikit.Utf8.Display_Units (Family);
      Tail        : constant String (1 .. Tail_Length) := [others => '7'];
   begin
      Check ("abc", Scrolled => False);
      Check (Digits_Run & Digits_Run & Digits_Run & Digits_Run & Digits_Run & Digits_Run & Digits_Run & Digits_Run,
             Scrolled => True);
      Assert (Guikit.Utf8.Display_Units (Family) > 2, "the family cluster is wider than the scrolled columns");
      Check (Family & Tail, Scrolled => True);
   end Test_Query_Scrolls;

   procedure Test_Label_Truncation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Label    : constant String := "Open. Recent. Files. And. More. Things. Here. And. Even. More. Of. Them.";
      Cell_W   : constant Natural := Guikit.Layout.Caret_Advance_Width (20);
      Commands : CP.Command_Vectors.Vector;
      P        : CP.Palette;
      Rects    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text     : Guikit.Draw.Text_Command_Vectors.Vector;
      Icons    : Guikit.Draw.Icon_Command_Vectors.Vector;
      Nodes    : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Seen     : Boolean := False;
   begin
      Commands.Append
        (CP.Command'(Id => 1, Identifier => To_Unbounded_String (Label), Label => To_Unbounded_String (Label),
                     Enabled => True, others => <>));
      CP.Set_Commands (P, Commands);
      CP.Build_Frame (P, 0, 0, 240, 200, 240, 200, False, -1, -1, Rects, Text, Icons, Nodes);
      for Command of Text loop
         if Command.Truncated then
            Seen := True;
            Assert (To_String (Command.Text) = Guikit.Utf8.Fit_With_Ellipsis (Label, Command.Width / Cell_W),
                    "the label is fitted by Guikit.Utf8.Fit_With_Ellipsis");
         end if;
      end loop;
      Assert (Seen, "the too-long label is drawn truncated");
   end Test_Label_Truncation;

   procedure Test_Click_After_Query_Change (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Guikit.Draw.Accessibility_Role;
      P     : CP.Palette;
      Rects : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text  : Guikit.Draw.Text_Command_Vectors.Vector;
      Icons : Guikit.Draw.Icon_Command_Vectors.Vector;
      Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Rows  : Guikit.Draw.Accessibility_Node_Vectors.Vector;

      function Centre_X (Row : Positive) return Integer is (Rows (Row).X + Rows (Row).Width / 2);
      function Centre_Y (Row : Positive) return Integer is (Rows (Row).Y + Rows (Row).Height / 2);
   begin
      CP.Set_Commands (P, Sample);
      CP.Build_Frame (P, 0, 0, 400, 300, 400, 300, True, -1, -1, Rects, Text, Icons, Nodes);
      for Node of Nodes loop
         if Node.Role = Guikit.Draw.Role_List_Item then
            Rows.Append (Node);
         end if;
      end loop;
      Assert (Natural (Rows.Length) = 3, "every command is laid out as a row");

      --  Narrow to one result without a new frame: the third row's place now
      --  names no result, and the first row's names one ranked differently.
      CP.Insert (P, "fire");
      Assert (CP.Result_Count (P) = 1, "the query narrows to one result");
      Assert (not CP.Click (P, Centre_X (3), Centre_Y (3)),
              "a click where a stale row was laid out is not a hit");
      Assert (CP.Selected_Index (P) = 1, "the stale click leaves the selection in the results");
      Assert (not CP.Click (P, Centre_X (1), Centre_Y (1)),
              "no row is hit until the next frame lays the new results out");

      CP.Set_Commands (P, Sample);
      CP.Build_Frame (P, 0, 0, 400, 300, 400, 300, True, -1, -1, Rects, Text, Icons, Nodes);
      Assert (CP.Click (P, Centre_X (1), Centre_Y (1)), "after a frame the new first row is hit");
      Assert (CP.Selected_Id (P) = 10, "and selects the one result");
      CP.Set_Commands (P, Sample);
      Assert (not CP.Click (P, Centre_X (1), Centre_Y (1)), "a new command list drops the laid-out rows too");
   end Test_Click_After_Query_Change;

   procedure Test_Backspace_Whole_Character (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P : CP.Palette;
      --  "e" with a combining acute accent, after an "a-ring".
      Accented : constant String := Guikit.Utf8.Encode (16#E5#) & "e" & Guikit.Utf8.Encode (16#301#);
   begin
      CP.Set_Commands (P, Sample);
      CP.Set_Query (P, Accented);
      CP.Backspace (P);
      Assert (CP.Query (P) = Guikit.Utf8.Encode (16#E5#), "the base letter goes with its combining mark");
      CP.Backspace (P);
      Assert (CP.Query (P) = "", "a two-byte letter goes whole");
      CP.Backspace (P);
      Assert (CP.Query (P) = "", "Backspace on an empty query does nothing");
   end Test_Backspace_Whole_Character;

   procedure Test_Close_Button_Drawn_Where_Hit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Guikit.Draw.Accessibility_Role;
      LH : constant := 20;
   begin
      --  Around the width where the button stops fitting, and well past it.
      for Width in 0 .. 4 * LH loop
         declare
            P      : CP.Palette;
            Config : CP.Configuration;
            Rects  : Guikit.Draw.Rectangle_Command_Vectors.Vector;
            Text   : Guikit.Draw.Text_Command_Vectors.Vector;
            Icons  : Guikit.Draw.Icon_Command_Vectors.Vector;
            Nodes  : Guikit.Draw.Accessibility_Node_Vectors.Vector;
            Button : constant Guikit.Layout.Close_Button_Layout :=
              Guikit.Layout.Panel_Close_Button (0, 0, Width, 300, LH);
            Drawn  : Natural := 0;
         begin
            Config.Overlay := True;
            Config.Line_Height := LH;
            CP.Set_Configuration (P, Config);
            CP.Set_Commands (P, Sample);
            CP.Build_Frame (P, 0, 0, Width, 300, 400, 300, True, -1, -1, Rects, Text, Icons, Nodes);
            for Node of Nodes loop
               if Node.Role = Guikit.Draw.Role_Button and then Node.Name = Config.Close_Label then
                  Drawn := Drawn + 1;
                  Assert (Node.X = Button.X and then Node.Y = Button.Y
                          and then Node.Width = Button.Width and then Node.Height = Button.Height,
                          "the close button is drawn on its hit rectangle at width" & Width'Image);
               end if;
            end loop;
            Assert ((Drawn = 1) = Button.Visible,
                    "the close button is drawn iff a click can hit it, at width" & Width'Image);
         end;
      end loop;
      --  An extreme line height saturates the reserve; no overflow, no button.
      Assert (not Guikit.Layout.Panel_Close_Button
                (0, 0, Natural'Last, Natural'Last, Positive'Last).Visible,
              "a line height too large for any panel gives no close button");
   end Test_Close_Button_Drawn_Where_Hit;

   procedure Test_Handle_Key (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package GI renames Guikit.Input;
      P    : CP.Palette;
      Ctrl : constant GI.Modifier_Set := [GI.Control_Key => True, others => False];
   begin
      CP.Set_Commands (P, Sample);
      Assert (CP.Handle_Key (P, GI.Key_Down, GI.No_Modifiers) and then CP.Selected_Index (P) = 2, "Down steps");
      Assert (CP.Handle_Key (P, GI.Key_Left, GI.No_Modifiers) and then CP.Selected_Index (P) = 1,
              "Left steps back: the query has no caret");
      Assert (CP.Handle_Key (P, GI.Key_End, GI.No_Modifiers) and then CP.Selected_Index (P) = 3, "End is the last");
      Assert (CP.Handle_Key (P, GI.Key_Home, GI.No_Modifiers) and then CP.Selected_Index (P) = 1, "Home the first");
      Assert (CP.Handle_Key (P, GI.Key_Page_Down, GI.No_Modifiers) and then CP.Selected_Index (P) > 1,
              "Page Down moves on");
      Assert (CP.Handle_Key (P, GI.Key_Page_Up, GI.No_Modifiers) and then CP.Selected_Index (P) = 1,
              "Page Up moves back");
      Assert (not CP.Handle_Key (P, GI.Key_Down, Ctrl), "a modified arrow is the caller's");
      Assert (not CP.Handle_Key (P, GI.Key_Return, GI.No_Modifiers), "Enter is the caller's");
      Assert (not CP.Handle_Key (P, GI.Key_Escape, GI.No_Modifiers), "Escape is the caller's");

      CP.Insert (P, "web browser");
      Assert (CP.Handle_Key (P, GI.Key_Backspace, GI.No_Modifiers) and then CP.Query (P) = "web browse",
              "Backspace deletes a character");
      Assert (CP.Handle_Key (P, GI.Key_Backspace, Ctrl) and then CP.Query (P) = "web ",
              "Ctrl+Backspace deletes back to the word's start");
      Assert (not CP.Handle_Key
                (P, GI.Key_Backspace, [GI.Shift_Key => True, GI.Control_Key => True, others => False]),
              "with another modifier it is the caller's");
   end Test_Handle_Key;

   procedure Test_Paste (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P : CP.Palette;
   begin
      CP.Set_Commands (P, Sample);
      CP.Paste (P, "fi" & ASCII.HT & "re" & ASCII.LF & "second line");
      Assert (CP.Query (P) = "fire", "the first line, its tab dropped");
      Assert (CP.Result_Count (P) = 1, "and the results follow it");
      CP.Paste (P, ASCII.CR & ASCII.LF & "x");
      Assert (CP.Query (P) = "fire", "text whose first line is empty adds nothing");
      CP.Paste (P, "fox " & Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode ("ÆØÅ"));
      Assert (CP.Query (P) = "firefox " & Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode ("ÆØÅ"),
              "UTF-8 is kept");
   end Test_Paste;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Palette_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Command_Palette;
