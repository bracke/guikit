with Guikit.Layout;
with Guikit.Utf8;
with Guikit.Utf8.Editing;
with Guikit.Widgets;

package body Guikit.Command_Palette is

   use Ada.Strings.Unbounded;
   use type Guikit.Draw.Render_Color;

   --  The width of a row's icon column at Guikit.Layout.Reference_Line_Height;
   --  it grows with the text like the rest of the chrome.
   Icon_Slot_Base : constant Natural := 36;
   --  Re-rank the commands for the current query unless the cached results
   --  already belong to this query and command list. Each Guikit.Palette
   --  item's Id is the one-based index into Commands, so results map straight
   --  back. An empty query keeps input order. A new ranking also drops the
   --  rows the last Build_Frame laid out: they map screen positions to the
   --  old ranking's indexes, so a click before the next frame must not pick
   --  from them.
   function Icon_Size (Line_Height : Positive) return Positive is
     (Positive'Max (1, Guikit.Layout.Scaled (Icon_Slot_Base, Line_Height)));

   procedure Refresh_Results (P : in out Palette) is
      Items : Guikit.Palette.Item_Vectors.Vector;
   begin
      if P.Ranked_Revision = P.Revision and then P.Ranked_Query = P.Field.Text then
         return;
      end if;
      for I in P.Commands.First_Index .. P.Commands.Last_Index loop
         declare
            C : constant Command := P.Commands.Element (I);
         begin
            Items.Append
              (Guikit.Palette.Item'
                 (Id          => I,
                  Identifier  => C.Identifier,
                  Label       => C.Label,
                  Description => C.Description,
                  Shortcut    => C.Shortcut,
                  Enabled     => C.Enabled,
                  Score       => 0));
         end;
      end loop;
      P.Ranked.Clear;
      if not P.Config.Filter then
         P.Ranked := P.Commands;
      else
         for Item of Guikit.Palette.Search (To_String (P.Field.Text), Items, P.Fold) loop
            P.Ranked.Append (P.Commands.Element (Item.Id));
         end loop;
      end if;
      P.Ranked_Query    := P.Field.Text;
      P.Ranked_Revision := P.Revision;
      P.Rows.Clear;
      if P.Ranked.Is_Empty then
         P.Selected := 0;
      elsif P.Selected not in 1 .. P.Ranked.Last_Index then
         P.Selected := 1;
      end if;
   end Refresh_Results;

   --  The number of commands matching the current query: the cached ranking,
   --  which every query or command-list edit keeps current.
   function Ranked_Count (P : Palette) return Natural is (Natural (P.Ranked.Length));

   --  After the query changes: re-rank, and reset the selection to the first
   --  result (or none).
   procedure Reset_Selection (P : in out Palette) is
   begin
      Refresh_Results (P);
      P.Selected := (if Ranked_Count (P) = 0 then 0 else 1);
      P.Offset   := 0;
   end Reset_Selection;

   --  Fit Text into Max_Cells display cells with the toolkit's one truncation
   --  rule; Truncated reports whether it was shortened.
   function Fit_To_Cells
     (Text      : String;
      Max_Cells : Natural;
      Truncated : out Boolean)
      return String is
   begin
      Truncated := Guikit.Utf8.Display_Units (Text) > Max_Cells;
      return Guikit.Utf8.Fit_With_Ellipsis (Text, Max_Cells);
   end Fit_To_Cells;

   procedure Set_Configuration (P : in out Palette; Config : Configuration) is
      Refilter : constant Boolean := Config.Filter /= P.Config.Filter;
   begin
      P.Config := Config;
      if Refilter then
         --  The rows are ranked again, filtered or not, the first selected.
         P.Revision := P.Revision + 1;
         Reset_Selection (P);
      end if;
   end Set_Configuration;

   procedure Set_Results_Name (P : in out Palette; Name : String) is
   begin
      P.Results_Name := To_Unbounded_String (Name);
   end Set_Results_Name;

   procedure Set_Folding (P : in out Palette; Fold : Guikit.Palette.Fold_Function) is
      use type Guikit.Palette.Fold_Function;
   begin
      if Fold /= P.Fold then
         P.Fold := Fold;
         P.Revision := P.Revision + 1;
         Refresh_Results (P);
      end if;
   end Set_Folding;

   procedure Set_Commands (P : in out Palette; Commands : Command_Vectors.Vector) is
   begin
      P.Commands := Commands;
      P.Revision := P.Revision + 1;
      Refresh_Results (P);
   end Set_Commands;

   procedure Set_Icon (P : in out Palette; Id : Natural; Icon : Command_Icon) is
   begin
      --  The ranked results are copies of the commands, so both are updated;
      --  the ranking itself does not depend on an icon and stays current.
      for C of P.Commands loop
         if C.Id = Id then
            C.Icon := Icon;
         end if;
      end loop;
      for C of P.Ranked loop
         if C.Id = Id then
            C.Icon := Icon;
         end if;
      end loop;
   end Set_Icon;

   procedure Insert (P : in out Palette; Text : String) is
   begin
      Guikit.Text_Fields.Insert (P.Field, Text);
      Reset_Selection (P);
   end Insert;

   procedure Backspace (P : in out Palette; By_Word : Boolean := False) is
      Old : constant Natural := Length (P.Field.Text);
   begin
      Guikit.Text_Fields.Delete (P.Field, Backward => True, By_Word => By_Word);
      if Length (P.Field.Text) /= Old then
         Reset_Selection (P);
      end if;
   end Backspace;

   procedure Paste (P : in out Palette; Text : String) is
      Line : Unbounded_String;
   begin
      for C of Text loop
         exit when C in ASCII.LF | ASCII.CR;
         if Character'Pos (C) >= 32 and then C /= ASCII.DEL then
            Append (Line, C);
         end if;
      end loop;
      if Length (Line) > 0 then
         Insert (P, To_String (Line));
      end if;
   end Paste;

   function Handle_Key
     (P         : in out Palette;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set)
      return Boolean
   is
      use type Guikit.Input.Key_Code;
      use type Guikit.Input.Modifier_Set;
      Plain      : constant Boolean := Modifiers = Guikit.Input.No_Modifiers;
      Navigation : constant Guikit.Input.Grid_Navigation := Guikit.Input.Grid_Navigation_Of (Key);
   begin
      if Key = Guikit.Input.Key_Backspace and then (Plain or else Guikit.Input.Control_Only (Modifiers)) then
         Backspace (P, By_Word => not Plain);
         return True;
      elsif not Plain then
         return False;
      end if;
      case Navigation.Move is
         when Guikit.Input.Grid_Step =>
            Move_Selection (P, Guikit.Input.List_Step (Navigation, Rows => 0, Across => True));
         when Guikit.Input.Grid_First =>
            Select_First (P);
         when Guikit.Input.Grid_Last =>
            Select_Last (P);
         when Guikit.Input.Grid_Page_Up =>
            Page (P, Down => False);
         when Guikit.Input.Grid_Page_Down =>
            Page (P, Down => True);
         when Guikit.Input.No_Grid_Move =>
            return False;
      end case;
      return True;
   end Handle_Key;

   procedure Set_Query (P : in out Palette; Query : String) is
   begin
      P.Field := (Text => To_Unbounded_String (Query), Cursor => Query'Length, others => <>);
      Reset_Selection (P);
   end Set_Query;

   procedure Reset (P : in out Palette) is
   begin
      P.Field    := (others => <>);
      Refresh_Results (P);
      P.Selected := 0;
      P.Offset   := 0;
      P.Rows.Clear;
   end Reset;

   procedure Move_Selection (P : in out Palette; Delta_Rows : Integer) is
      Count : constant Long_Long_Integer := Long_Long_Integer (Ranked_Count (P));
      Start : constant Natural := (if P.Config.Wrap_Selection then Natural'Max (1, P.Selected) else P.Selected);
      Next  : constant Long_Long_Integer := Long_Long_Integer (Start) + Long_Long_Integer (Delta_Rows);
   begin
      if Count = 0 then
         P.Selected := 0;
      elsif P.Config.Wrap_Selection then
         P.Selected := Natural ((Next - 1) mod Count + 1);
      else
         P.Selected := Natural (Long_Long_Integer'Max (1, Long_Long_Integer'Min (Next, Count)));
      end if;
   end Move_Selection;

   procedure Select_First (P : in out Palette) is
   begin
      P.Selected := (if Ranked_Count (P) = 0 then 0 else 1);
   end Select_First;

   procedure Select_Last (P : in out Palette) is
   begin
      P.Selected := Ranked_Count (P);
   end Select_Last;

   procedure Page (P : in out Palette; Down : Boolean) is
      Step : constant Integer := Integer'Max (1, P.Visible_Rows);
   begin
      Move_Selection (P, (if Down then Step else -Step));
   end Page;

   --  Bring the selection into the results the offset shows, which the next
   --  frame would otherwise scroll back to it.
   procedure Select_In_View (P : in out Palette) is
   begin
      if P.Selected > 0 and then P.Visible_Rows > 0 then
         P.Selected :=
           Natural'Min
             (Ranked_Count (P),
              Natural'Max (P.Offset + 1, Natural'Min (P.Selected, P.Offset + P.Visible_Rows)));
      end if;
   end Select_In_View;

   procedure Press_Scrollbar (P : in out Palette; X, Y : Integer; Taken : out Boolean) is
   begin
      Guikit.Scroll_Bars.Press (P.Bar, X, Y, P.Offset, Taken);
      if Taken then
         Select_In_View (P);
      end if;
   end Press_Scrollbar;

   procedure Drag_Scrollbar (P : in out Palette; Y : Integer) is
      Before : constant Natural := P.Offset;
   begin
      Guikit.Scroll_Bars.Drag (P.Bar, Y, P.Offset);
      if P.Offset /= Before then
         Select_In_View (P);
      end if;
   end Drag_Scrollbar;

   function Click (P : in out Palette; X : Integer; Y : Integer) return Boolean is
   begin
      for Row of P.Rows loop
         --  Rows always belong to the current ranking (a re-rank clears them),
         --  but a row that names no current result is never a hit.
         if Row.Result_Index <= Ranked_Count (P)
           and then X >= Row.X and then X < Row.X + Row.W
           and then Y >= Row.Y and then Y < Row.Y + Row.H
         then
            P.Selected := Row.Result_Index;
            return True;
         end if;
      end loop;
      return False;
   end Click;

   function Query (P : Palette) return String is (To_String (P.Field.Text));

   function Query_Field (P : Palette) return Guikit.Text_Fields.Field_State is (P.Field);

   procedure Select_Query (P : in out Palette; Cursor : Natural; Anchor : Natural) is
      Text : constant String := To_String (P.Field.Text);
   begin
      P.Field.Cursor := Guikit.Utf8.Editing.Boundary_At_Or_Before (Text, Natural'Min (Cursor, Text'Length));
      P.Field.Anchor := Guikit.Utf8.Editing.Boundary_At_Or_Before (Text, Natural'Min (Anchor, Text'Length));
      P.Field.Selecting := P.Field.Anchor /= P.Field.Cursor;
   end Select_Query;

   function Drawn_Query (P : Palette) return Guikit.Text_Fields.Drawn_Field is (P.Drawn);

   function Selected_Index (P : Palette) return Natural is (P.Selected);

   function Result_Count (P : Palette) return Natural is (Ranked_Count (P));

   function Selected_Id (P : Palette) return Natural is
   begin
      if P.Selected in 1 .. Ranked_Count (P) then
         return P.Ranked.Element (P.Selected).Id;
      end if;
      return 0;
   end Selected_Id;

   function Results (P : Palette) return Command_Vectors.Vector is (P.Ranked);

   procedure Build_Frame
     (P             : in out Palette;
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
      Icons         : out Guikit.Draw.Icon_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Has_Glyph     : access function (Codepoint : Natural) return Boolean := null) is separate;

end Guikit.Command_Palette;
