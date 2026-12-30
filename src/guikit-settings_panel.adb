with Ada.Strings.Fixed;

with Guikit.Layout;
with Guikit.Segmented;
with Guikit.Utf8;
with Guikit.Utf8.Editing;
with Guikit.Widgets;

package body Guikit.Settings_Panel is

   use Ada.Strings.Unbounded;

   --  ----- small value helpers -------------------------------------------------

   function Is_True (Value : UString) return Boolean is (To_String (Value) = "true");

   function To_Int (Value : UString; Default : Integer) return Integer is
   begin
      return Integer'Value (To_String (Value));
   exception
      --  Not a number: the field's default stands, as for an empty value.
      when others =>
         return Default;
   end To_Int;

   --  The 1-based index of Value within a field's Option_Values, or 0.
   function Option_Index (F : Field) return Natural is
   begin
      for I in F.Option_Values.First_Index .. F.Option_Values.Last_Index loop
         if F.Option_Values.Element (I) = F.Value then
            return I;
         end if;
      end loop;
      return 0;
   end Option_Index;

   function Is_Focusable (F : Field) return Boolean is (F.Kind /= Section);

   --  ----- sections (tabs) ------------------------------------------------------

   function Section_Count (P : Panel) return Natural is
      Count : Natural := 0;
   begin
      for F of P.Fields loop
         if F.Kind = Section then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Section_Count;

   function Active_Section (P : Panel) return Natural is (P.Active);

   --  The one-based section ordinal enclosing a field, or 0 for a field that
   --  precedes the first Section (the always-visible preamble).
   function Field_Section (P : Panel; Index : Positive) return Natural is
      Ord : Natural := 0;
   begin
      for I in P.Fields.First_Index .. Index loop
         if P.Fields.Element (I).Kind = Section then
            Ord := Ord + 1;
         end if;
      end loop;
      return Ord;
   end Field_Section;

   --  Whether a field is rendered as a row now: never a Section header (those are
   --  the tabs), and only when it is in the preamble or the active section.
   function Field_Is_Visible (P : Panel; Index : Positive) return Boolean is
   begin
      if Index not in 1 .. Natural (P.Fields.Length)
        or else P.Fields.Element (Index).Kind = Section
      then
         return False;
      end if;
      declare
         Ord : constant Natural := Field_Section (P, Index);
      begin
         return Ord = 0 or else Ord = P.Active;
      end;
   end Field_Is_Visible;

   --  The label of the Ordinal-th Section field.
   function Section_Label (P : Panel; Ordinal : Positive) return UString is
      Count : Natural := 0;
   begin
      for F of P.Fields loop
         if F.Kind = Section then
            Count := Count + 1;
            if Count = Ordinal then
               return F.Label;
            end if;
         end if;
      end loop;
      return Null_Unbounded_String;
   end Section_Label;

   --  Focus field Index (0 for none). A Buttons row's highlighted button
   --  holds only while that row keeps the focus.
   procedure Set_Focus (P : in out Panel; Index : Natural) is
   begin
      if Index /= P.Focused then
         P.Button_Field := 0;
      end if;
      P.Focused := Index;
   end Set_Focus;

   procedure Set_Active_Section (P : in out Panel; Ordinal : Natural) is
      Count : constant Natural := Section_Count (P);
   begin
      if Count = 0 then
         P.Active := 1;
         return;
      end if;
      P.Hits.Clear;
      P.Active    := Natural'Max (1, Natural'Min (Ordinal, Count));
      P.Offset    := 0;
      Set_Focus (P, 0);
      P.Capturing := 0;
      Close_List (P);
      for I in P.Fields.First_Index .. P.Fields.Last_Index loop
         if Field_Is_Visible (P, I) and then Field_Section (P, I) = P.Active then
            Set_Focus (P, I);
            exit;
         end if;
      end loop;
   end Set_Active_Section;

   --  ----- configuration + fields ----------------------------------------------

   procedure Set_Configuration (P : in out Panel; Config : Configuration) is
   begin
      P.Config := Config;
   end Set_Configuration;

   procedure Set_Fields (P : in out Panel; Fields : Field_Vectors.Vector) is
      use type Field_Vectors.Vector;
      use type UString_Vectors.Vector;
      Count : Natural;

      function Still_Active (Index : Natural; Kind : Field_Kind) return Boolean is
        (Index in 1 .. Fields.Last_Index and then Index <= P.Fields.Last_Index
         and then Fields (Index).Enabled and then Fields (Index).Kind = Kind
         and then Fields (Index).Key = P.Fields (Index).Key
         and then Fields (Index).Option_Values = P.Fields (Index).Option_Values
         and then Fields (Index).Option_Labels = P.Fields (Index).Option_Labels);
   begin
      if Fields /= P.Fields then
         P.Hits.Clear;
         if P.Capturing /= 0 and then not Still_Active (P.Capturing, Shortcut) then
            Cancel_Capture (P);
         end if;
         if P.Listed /= 0 and then not Still_Active (P.Listed, Dropdown) then
            Close_List (P);
         end if;
         if P.Caret_Field /= 0 and then not Still_Active (P.Caret_Field, Text) then
            P.Caret_Field := 0;
         end if;
         P.Fields := Fields;
      end if;
      Count := Section_Count (P);
      P.Active := (if Count = 0 then 1 else Natural'Max (1, Natural'Min (P.Active, Count)));
      if P.Capturing /= 0 and then not Field_Is_Visible (P, P.Capturing) then
         Cancel_Capture (P);
      end if;
      if P.Listed /= 0 and then not Field_Is_Visible (P, P.Listed) then
         Close_List (P);
      end if;
      if P.Focused > Natural (P.Fields.Length) then
         Set_Focus (P, 0);
      end if;
      --  Keep focus on a still-visible field; otherwise land on the first field of
      --  the active section, so opening the panel focuses a setting rather than the
      --  preamble action buttons. Fall back to the first visible field (the
      --  preamble) only when the active section has none.
      if P.Focused = 0 or else not Field_Is_Visible (P, P.Focused) then
         Set_Focus (P, 0);
         for I in P.Fields.First_Index .. P.Fields.Last_Index loop
            if Field_Is_Visible (P, I) and then Field_Section (P, I) = P.Active then
               Set_Focus (P, I);
               exit;
            end if;
         end loop;
         if P.Focused = 0 then
            for I in P.Fields.First_Index .. P.Fields.Last_Index loop
               if Field_Is_Visible (P, I) then
                  Set_Focus (P, I);
                  exit;
               end if;
            end loop;
         end if;
      end if;
   end Set_Fields;

   procedure Reset (P : in out Panel) is
   begin
      Set_Focus (P, 0);
      P.Capturing := 0;
      P.Active    := 1;
      P.Offset    := 0;
      P.Followed  := 0;
      Close_List (P);
      P.Hits.Clear;
      P.Pending := (Kind => No_Change, others => <>);
   end Reset;

   --  ----- change plumbing ------------------------------------------------------

   --  An edit brings the focused row back into view on the next frame, even
   --  when the wheel had scrolled away from it: the user is acting on it.
   procedure Emit_Value (P : in out Panel; Key, Value : UString) is
   begin
      P.Pending  := (Kind => Value_Changed, Key => Key, Value => Value);
      P.Followed := 0;
   end Emit_Value;

   procedure Emit_Button (P : in out Panel; Key, Button : UString) is
   begin
      P.Pending  := (Kind => Button_Pressed, Key => Key, Value => Button);
      P.Followed := 0;
   end Emit_Button;

   function Take_Change (P : in out Panel) return Change is
      Result : constant Change := P.Pending;
   begin
      P.Pending := (Kind => No_Change, others => <>);
      return Result;
   end Take_Change;

   --  ----- queries --------------------------------------------------------------

   function Focused_Field (P : Panel; Ok : out Boolean) return Field is
   begin
      Ok := P.Focused in 1 .. Natural (P.Fields.Length);
      if Ok then
         return P.Fields.Element (P.Focused);
      end if;
      return (others => <>);
   end Focused_Field;

   function Focused_Kind (P : Panel) return Field_Kind is
      Ok : Boolean;
      F  : constant Field := Focused_Field (P, Ok);
   begin
      return (if Ok then F.Kind else Section);
   end Focused_Kind;

   function Focused_Button (P : Panel) return Natural is
      Ok : Boolean;
      F  : constant Field := Focused_Field (P, Ok);
   begin
      if not Ok or else F.Kind /= Buttons then
         return 0;
      end if;
      return (if P.Button_Field = P.Focused and then P.Button <= Natural (F.Option_Values.Length) then P.Button
              else 1);
   end Focused_Button;

   procedure Press_Focused_Button (P : in out Panel) is
      Ok : Boolean;
      F  : constant Field := Focused_Field (P, Ok);
      J  : constant Natural := Focused_Button (P);
   begin
      if Ok and then F.Enabled and then J in 1 .. Natural (F.Option_Values.Length) then
         Emit_Button (P, F.Key, F.Option_Values.Element (J));
      end if;
   end Press_Focused_Button;

   function Focused_Key (P : Panel) return String is
      Ok : Boolean;
      F  : constant Field := Focused_Field (P, Ok);
   begin
      return (if Ok then To_String (F.Key) else "");
   end Focused_Key;

   function Focused_Value (P : Panel) return String is
      Ok : Boolean;
      F  : constant Field := Focused_Field (P, Ok);
   begin
      return (if Ok then To_String (F.Value) else "");
   end Focused_Value;

   --  ----- navigation + editing -------------------------------------------------

   function Handle_Key
     (P         : in out Panel;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set) return Boolean
   is
      Ctrl   : constant Boolean := Modifiers (Guikit.Input.Control_Key);
      Shift  : constant Boolean := Modifiers (Guikit.Input.Shift_Key);
      Alt_Or_Meta : constant Boolean := Modifiers (Guikit.Input.Alt_Key) or else Modifiers (Guikit.Input.Meta_Key);
      use type Guikit.Input.Key_Code;
   begin
      if Handle_List_Key (P, Key, Modifiers) then
         return True;
      elsif Alt_Or_Meta then
         return False;
      elsif Focused_Kind (P) = Buttons and then Key in Guikit.Input.Key_Return | Guikit.Input.Key_Space then
         if Ctrl or else Shift then
            return False;
         end if;
         Press_Focused_Button (P);
         return True;
      end if;
      case Key is
         when Guikit.Input.Key_Up | Guikit.Input.Key_Down =>
            if Ctrl or else Shift then
               return False;
            end if;
            Move_Focus (P, (if Key = Guikit.Input.Key_Up then -1 else 1));
         when Guikit.Input.Key_Tab =>
            if Ctrl then
               declare
                  Count  : constant Natural := Section_Count (P);
                  Active : constant Natural := Active_Section (P);
               begin
                  if Count > 0 then
                     Set_Active_Section
                       (P,
                        (if Shift then (if Active <= 1 then Count else Active - 1)
                         else (if Active >= Count then 1 else Active + 1)));
                  end if;
               end;
            else
               Move_Focus (P, (if Shift then -1 else 1));
            end if;
         when Guikit.Input.Key_Left | Guikit.Input.Key_Right | Guikit.Input.Key_Space =>
            if Ctrl or else Shift then
               return False;
            end if;
            Cycle_Choice (P, Forward => Key /= Guikit.Input.Key_Left);
         when others =>
            return False;
      end case;
      return True;
   end Handle_Key;

   procedure Move_Focus (P : in out Panel; Delta_Rows : Integer) is
      N    : constant Natural := Natural (P.Fields.Length);
      Step : constant Integer := (if Delta_Rows >= 0 then 1 else -1);
      I    : Integer := (if P.Focused = 0 then (if Step > 0 then 0 else N + 1) else P.Focused);
      Original : constant Natural := P.Focused;
   begin
      for Unused in 1 .. abs Long_Long_Integer (Delta_Rows) loop
         loop
            I := I + Step;
            exit when I < 1 or else I > N;
            exit when Field_Is_Visible (P, I);
         end loop;
         exit when I < 1 or else I > N;
         Set_Focus (P, I);
      end loop;
      if P.Focused /= Original then
         P.Caret_Field := 0;  --  the newly focused field's caret starts at its end
         P.Capturing := 0;   --  moving focus cancels any in-progress capture
         Close_List (P);
      end if;
   end Move_Focus;

   procedure Cycle_Choice (P : in out Panel; Forward : Boolean) is
      Ok : Boolean;
      F  : Field := Focused_Field (P, Ok);
   begin
      if not Ok or else not F.Enabled then
         return;
      end if;
      case F.Kind is
         when Toggle =>
            F.Value := To_Unbounded_String (if Is_True (F.Value) then "false" else "true");
            P.Fields.Replace_Element (P.Focused, F);
            Emit_Value (P, F.Key, F.Value);
         when Choice | Dropdown =>
            declare
               Count : constant Natural := Natural (F.Option_Values.Length);
               Cur   : constant Natural := Option_Index (F);
               Next  : Integer;
            begin
               if Count = 0 then
                  return;
               end if;
               Next := (if Cur = 0 then 1 else Cur) + (if Forward then 1 else -1);
               if Next < 1 then
                  Next := Count;
               elsif Next > Count then
                  Next := 1;
               end if;
               F.Value := F.Option_Values.Element (Next);
               P.Fields.Replace_Element (P.Focused, F);
               Emit_Value (P, F.Key, F.Value);
            end;
         when Number =>
            Step_Number (P, Up => Forward);
         when Buttons =>
            declare
               Count : constant Natural := Natural (F.Option_Values.Length);
               Now   : constant Natural := Focused_Button (P);
            begin
               if Count > 0 then
                  P.Button_Field := P.Focused;
                  P.Button := (if Forward then Now mod Count + 1 elsif Now <= 1 then Count else Now - 1);
               end if;
            end;
         when others =>
            null;
      end case;
   end Cycle_Choice;

   procedure Step_Number (P : in out Panel; Up : Boolean) is
      Ok : Boolean;
      F  : Field := Focused_Field (P, Ok);
   begin
      if not Ok or else F.Kind /= Number or else not F.Enabled then
         return;
      end if;
      declare
         Cur  : constant Integer := To_Int (F.Value, F.Min);
         Next : constant Integer :=
           (if Cur < F.Min then F.Min
            elsif Cur > F.Max then F.Max
            elsif Up and then Cur < F.Max then Cur + 1
            elsif not Up and then Cur > F.Min then Cur - 1
            else Cur);
      begin
         if Next /= Cur then
            F.Value := To_Unbounded_String (Ada.Strings.Fixed.Trim (Integer'Image (Next), Ada.Strings.Left));
            P.Fields.Replace_Element (P.Focused, F);
            Emit_Value (P, F.Key, F.Value);
         end if;
      end;
   end Step_Number;

   procedure Set_Focused_Value (P : in out Panel; Text : String) is
      Ok : Boolean;
      F  : Field := Focused_Field (P, Ok);
   begin
      if not Ok or else not F.Enabled or else F.Kind /= Settings_Panel.Text then
         return;
      end if;
      F.Value := To_Unbounded_String (Text);
      P.Fields.Replace_Element (P.Focused, F);
      Emit_Value (P, F.Key, F.Value);
   end Set_Focused_Value;

   function Focused_Caret (P : Panel) return Natural is
      Ok : Boolean;
      F  : constant Field := Focused_Field (P, Ok);
   begin
      if not Ok or else not F.Enabled or else F.Kind /= Settings_Panel.Text then
         return 0;
      end if;
      declare
         Value : constant String := To_String (F.Value);
      begin
         return
           (if P.Caret_Field = P.Focused
            then Guikit.Utf8.Editing.Boundary_At_Or_Before (Value, Natural'Min (P.Caret, Value'Length))
            else Value'Length);
      end;
   end Focused_Caret;

   procedure Set_Focused_Caret (P : in out Panel; Position : Natural) is
      Ok : Boolean;
      F  : constant Field := Focused_Field (P, Ok);
   begin
      if not Ok or else not F.Enabled or else F.Kind /= Settings_Panel.Text then
         return;
      end if;
      declare
         Value : constant String := To_String (F.Value);
      begin
         P.Caret := Guikit.Utf8.Editing.Boundary_At_Or_Before (Value, Natural'Min (Position, Value'Length));
         P.Anchor := P.Caret;
         P.Caret_Field := P.Focused;
      end;
   end Set_Focused_Caret;

   function Focused_Text_Field (P : Panel) return Guikit.Text_Fields.Field_State is
      Ok    : Boolean;
      F     : constant Field := Focused_Field (P, Ok);
      Caret : constant Natural := Focused_Caret (P);
      Other : Natural;
   begin
      if not Ok or else not F.Enabled or else F.Kind /= Settings_Panel.Text then
         return (others => <>);
      end if;
      Other :=
        (if P.Caret_Field = P.Focused
         then Guikit.Utf8.Editing.Boundary_At_Or_Before
                (To_String (F.Value), Natural'Min (P.Anchor, Length (F.Value)))
         else Caret);
      return (Text => F.Value, Cursor => Caret, Anchor => Other, Selecting => Other /= Caret);
   end Focused_Text_Field;

   procedure Select_Focused_Text (P : in out Panel; Cursor : Natural; Anchor : Natural) is
   begin
      Set_Focused_Caret (P, Anchor);
      declare
         From : constant Natural := Focused_Caret (P);
      begin
         Set_Focused_Caret (P, Cursor);
         P.Anchor := From;
      end;
   end Select_Focused_Text;

   --  Where a hit's Text field was drawn.
   function Drawn_At (P : Panel; H : Hit_Rect) return Guikit.Text_Fields.Drawn_Field is
     (X           => H.X,
      Y           => H.Y,
      Width       => H.W,
      Height      => H.H,
      Line_Height => P.Config.Line_Height,
      Scrolled    => (if P.Drawn_Field = H.Field_Index then P.Scrolled else (others => <>)));

   function Placed_Glyphs (P : Panel) return Placed_Glyph_Vectors.Vector is (P.Glyphs);

   function Drawn_Text (P : Panel) return Guikit.Text_Fields.Drawn_Field is
   begin
      for H of P.Hits loop
         if H.Kind = Hit_Text and then H.Field_Index = P.Focused then
            return Drawn_At (P, H);
         end if;
      end loop;
      return (others => <>);
   end Drawn_Text;

   procedure Begin_Capture (P : in out Panel) is
      Ok : Boolean;
      F  : constant Field := Focused_Field (P, Ok);
   begin
      if Ok and then F.Enabled and then F.Kind = Shortcut then
         P.Capturing := P.Focused;
      end if;
   end Begin_Capture;

   function Is_Capturing (P : Panel) return Boolean is
     (P.Capturing in 1 .. Natural (P.Fields.Length));

   function Capturing_Key (P : Panel) return String is
   begin
      if P.Capturing in 1 .. Natural (P.Fields.Length) then
         return To_String (P.Fields.Element (P.Capturing).Key);
      end if;
      return "";
   end Capturing_Key;

   procedure Set_Captured_Shortcut (P : in out Panel; Text : String) is
   begin
      if P.Capturing not in 1 .. Natural (P.Fields.Length) then
         return;
      end if;
      declare
         F : Field := P.Fields.Element (P.Capturing);
      begin
         if not F.Enabled or else F.Kind /= Shortcut then
            Cancel_Capture (P);
            return;
         end if;
         F.Value := To_Unbounded_String (Text);
         P.Fields.Replace_Element (P.Capturing, F);
         P.Capturing := 0;
         Emit_Value (P, F.Key, F.Value);
      end;
   end Set_Captured_Shortcut;

   procedure Cancel_Capture (P : in out Panel) is
   begin
      P.Capturing := 0;
   end Cancel_Capture;

   function List_Is_Open (P : Panel) return Boolean is (Guikit.Dropdown.Is_Open (P.List));

   procedure Close_List (P : in out Panel) is
   begin
      Guikit.Dropdown.Close (P.List);
      P.Listed := 0;
   end Close_List;

   --  Open the focused field's list, when it is an enabled Dropdown.
   procedure Open_List (P : in out Panel) is
      Ok : Boolean;
      F  : constant Field := Focused_Field (P, Ok);
   begin
      if Ok and then F.Enabled and then F.Kind = Dropdown then
         Guikit.Dropdown.Open (P.List, Natural (F.Option_Labels.Length), Option_Index (F));
         P.Listed := (if List_Is_Open (P) then P.Focused else 0);
         P.Followed := 0;
      end if;
   end Open_List;

   --  Carry out what an input did to the open list: a chosen option becomes
   --  its field's value, reported when it is another than before.
   procedure Follow_List (P : in out Panel; Result : Guikit.Dropdown.Outcome) is
      Option : constant Natural := Guikit.Dropdown.Highlighted (P.List);
      Index  : constant Natural := P.Listed;
   begin
      case Result is
         when Guikit.Dropdown.Ignored | Guikit.Dropdown.Updated =>
            null;
         when Guikit.Dropdown.Dismissed =>
            Close_List (P);
         when Guikit.Dropdown.Chosen =>
            Close_List (P);
            if Index in 1 .. Natural (P.Fields.Length) then
               declare
                  F : Field := P.Fields.Element (Index);
               begin
                  if F.Enabled and then F.Kind = Dropdown
                    and then Option in 1 .. Natural (F.Option_Values.Length)
                    and then F.Option_Values.Element (Option) /= F.Value
                  then
                     F.Value := F.Option_Values.Element (Option);
                     P.Fields.Replace_Element (Index, F);
                     Emit_Value (P, F.Key, F.Value);
                  end if;
               end;
            end if;
      end case;
   end Follow_List;

   function Handle_List_Key
     (P         : in out Panel;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set) return Boolean
   is
      use type Guikit.Dropdown.Outcome;
   begin
      if List_Is_Open (P) then
         declare
            Result : constant Guikit.Dropdown.Outcome := Guikit.Dropdown.Handle_Key (P.List, Key, Modifiers);
         begin
            Follow_List (P, Result);
            return Result /= Guikit.Dropdown.Ignored;
         end;
      elsif Guikit.Dropdown.Opens (Key, Modifiers) then
         Open_List (P);
         return List_Is_Open (P);
      else
         return False;
      end if;
   end Handle_List_Key;

   procedure Type_Text (P : in out Panel; Text : String) is
   begin
      if P.Listed in 1 .. Natural (P.Fields.Length) then
         Guikit.Dropdown.Type_Text (P.List, P.Fields.Element (P.Listed).Option_Labels, Text);
      end if;
   end Type_Text;

   --  How many fields are rendered as rows now (Field_Is_Visible, counted in
   --  one pass): the preamble plus the active section, never a header.
   function Visible_Field_Count (P : Panel) return Natural is
      Ord   : Natural := 0;
      Count : Natural := 0;
   begin
      for F of P.Fields loop
         if F.Kind = Section then
            Ord := Ord + 1;
         elsif Ord = 0 or else Ord = P.Active then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Visible_Field_Count;

   procedure Scroll (P : in out Panel; Lines : Integer) is
      --  Against the rows actually shown -- not every field, which counts the
      --  section headers and the hidden sections' rows and let the wheel run
      --  past the end into blank space.
      Rows       : constant Natural := Visible_Field_Count (P);
      Max_Scroll : constant Natural :=
        (if Rows > P.Visible_Rows then Rows - P.Visible_Rows else 0);
      Next : constant Long_Long_Integer := Long_Long_Integer (P.Offset) + Long_Long_Integer (Lines);
   begin
      if List_Is_Open (P) then
         Guikit.Dropdown.Scroll (P.List, Lines);
         return;
      end if;
      P.Offset := Natural (Long_Long_Integer'Max (0, Long_Long_Integer'Min (Next, Long_Long_Integer (Max_Scroll))));
   end Scroll;

   function Scroll_Offset (P : Panel) return Natural is
     (if List_Is_Open (P) then Guikit.Dropdown.Scroll_Offset (P.List) else P.Offset);

   procedure Press_Scrollbar (P : in out Panel; X, Y : Integer; Taken : out Boolean) is
   begin
      if List_Is_Open (P) then
         Guikit.Dropdown.Press_Scrollbar (P.List, X, Y, Taken);
      else
         Guikit.Scroll_Bars.Press (P.Bar, X, Y, P.Offset, Taken);
      end if;
   end Press_Scrollbar;

   procedure Drag_Scrollbar (P : in out Panel; Y : Integer) is
   begin
      if List_Is_Open (P) then
         Guikit.Dropdown.Drag_Scrollbar (P.List, Y);
      else
         Guikit.Scroll_Bars.Drag (P.Bar, Y, P.Offset);
      end if;
   end Drag_Scrollbar;

   function Click (P : in out Panel; X : Integer; Y : Integer) return Boolean is
   begin
      --  The open list has every click: one outside it only closes it.
      if List_Is_Open (P) then
         Follow_List (P, Guikit.Dropdown.Click (P.List, X, Y));
         return True;
      end if;
      --  Latest first: a control's box (toggle, choice cell, stepper) is
      --  registered after the row it sits in and must win over that row's
      --  focus hit, or a click on the control only focuses the row.
      for Position in reverse 1 .. P.Hits.Last_Index loop
         declare
            H : constant Hit_Rect := P.Hits.Element (Position);
         begin
            if X >= H.X and then X < H.X + H.W and then Y >= H.Y and then Y < H.Y + H.H then
               if H.Kind = Hit_Tab then
                  Set_Active_Section (P, H.Option);
                  return True;
               elsif H.Field_Index in 1 .. Natural (P.Fields.Length) then
                  declare
                     F : Field := P.Fields.Element (H.Field_Index);
                  begin
                     Set_Focus (P, H.Field_Index);
                     P.Caret_Field := 0;
                     --  Any click disarms a pending capture; a click on a Shortcut
                     --  row re-arms it below (the row-level Hit_Focus is the reliable
                     --  hit, since it shadows any control-box hit within the row).
                     P.Capturing := 0;
                     case H.Kind is
                        when Hit_Focus =>
                           if F.Enabled and then F.Kind = Shortcut then
                              P.Capturing := H.Field_Index;
                           end if;
                        when Hit_Toggle =>
                           if F.Enabled then
                              F.Value := To_Unbounded_String (if Is_True (F.Value) then "false" else "true");
                              P.Fields.Replace_Element (H.Field_Index, F);
                              Emit_Value (P, F.Key, F.Value);
                           end if;
                        when Hit_Choice =>
                           if F.Enabled and then H.Option in 1 .. Natural (F.Option_Values.Length) then
                              F.Value := F.Option_Values.Element (H.Option);
                              P.Fields.Replace_Element (H.Field_Index, F);
                              Emit_Value (P, F.Key, F.Value);
                           end if;
                        when Hit_Text =>
                           Set_Focused_Caret
                             (P, Guikit.Text_Fields.Cursor_At (Drawn_At (P, H), To_String (F.Value), X));
                        when Hit_Dropdown =>
                           Open_List (P);
                        when Hit_Step_Down =>
                           Step_Number (P, Up => False);
                        when Hit_Step_Up =>
                           Step_Number (P, Up => True);
                        when Hit_Button =>
                           if F.Enabled and then H.Option in 1 .. Natural (F.Option_Values.Length) then
                              P.Button_Field := H.Field_Index;
                              P.Button := H.Option;
                              Emit_Button (P, F.Key, F.Option_Values.Element (H.Option));
                           end if;
                        when Hit_Tab =>
                           null;  --  handled above, before the field-index branch
                     end case;
                  end;
               end if;
               return True;
            end if;
         end;
      end loop;
      return False;
   end Click;

   --  ----- rendering ------------------------------------------------------------

   type Index_Array is array (Positive range <>) of Natural;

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
      Tooltip_Ready : Boolean := True) is separate;

end Guikit.Settings_Panel;
