with Guikit.Layout;
with Guikit.Widgets;

package body Guikit.Row_Form is

   use Ada.Strings.Unbounded;
   use Guikit.Layout;
   use type Guikit.Input.Key_Code;
   use type Guikit.Dropdown.Outcome;

   Nowhere : constant Place := (Row => 0, Cell => 0);

   --  A row's height, with the room between it and the next.
   function Row_Height (Line_Height : Positive) return Positive is
     (Line_Height + Scaled (Settings_Row_Gap, Line_Height));

   --  The room over a row that a line parts from the one before.
   function Line_Room (Line_Height : Positive) return Natural is (Scaled (12, Line_Height));

   --  What stands above the first row, and below the last.
   function Head_Height (Line_Height : Positive) return Natural is
     (Close_Button_Reserve (Line_Height) + Scaled (4, Line_Height));
   function Foot_Height (Line_Height : Positive) return Natural is (Scaled (Settings_Pane_Padding, Line_Height));

   function Is_Place (F : Form; At_Place : Place) return Boolean is
     (At_Place.Row in 1 .. F.Rows.Last_Index
      and then At_Place.Cell in 1 .. F.Rows.Constant_Reference (At_Place.Row).Cells.Last_Index);

   function Cell_At (F : Form; At_Place : Place) return Cell is
     (if Is_Place (F, At_Place) then F.Rows.Constant_Reference (At_Place.Row).Cells.Element (At_Place.Cell)
      else (others => <>));

   function Takes_Keyboard (Item : Cell) return Boolean is
     (Item.Enabled and then Item.Kind in Choice | Entry_Field | Button);

   function Place_Of (F : Form; Key : UString) return Place is
   begin
      if Length (Key) > 0 then
         for R in 1 .. F.Rows.Last_Index loop
            for C in 1 .. F.Rows.Constant_Reference (R).Cells.Last_Index loop
               if F.Rows.Constant_Reference (R).Cells.Constant_Reference (C).Key = Key then
                  return (R, C);
               end if;
            end loop;
         end loop;
      end if;
      return Nowhere;
   end Place_Of;

   --  Put the keyboard at At_Place, a field with its caret at the end.
   procedure Move_To (F : in out Form; At_Place : Place) is
      Item : constant Cell := Cell_At (F, At_Place);
   begin
      F.Focus := At_Place;
      F.Reveal := True;
      F.Edit :=
        (if Item.Kind = Entry_Field then (Text => Item.Value, Cursor => Length (Item.Value), others => <>)
         else (others => <>));
   end Move_To;

   --  The next control after From that takes the keyboard, round the ends;
   --  From itself when it is the only one, Nowhere for none.
   function Next_Place (F : Form; From : Place; Forward : Boolean) return Place is
      Every : array (1 .. 1000) of Place;
      Count : Natural := 0;
      Here  : Natural := 0;
   begin
      for R in 1 .. F.Rows.Last_Index loop
         for C in 1 .. F.Rows.Constant_Reference (R).Cells.Last_Index loop
            if Count < Every'Last and then Takes_Keyboard (F.Rows.Constant_Reference (R).Cells.Element (C)) then
               Count := Count + 1;
               Every (Count) := (R, C);
               if (R, C) = From then
                  Here := Count;
               end if;
            end if;
         end loop;
      end loop;
      if Count = 0 then
         return Nowhere;
      elsif Here = 0 then
         return Every (if Forward then 1 else Count);
      end if;
      return Every (if Forward then Here mod Count + 1 else (Here + Count - 2) mod Count + 1);
   end Next_Place;

   --  The control nearest From's place in the next row that has one, From
   --  itself at the last.
   function Beside (F : Form; From : Place; Down : Boolean) return Place is
      R : Integer := From.Row;
   begin
      loop
         R := R + (if Down then 1 else -1);
         exit when R not in 1 .. F.Rows.Last_Index;
         declare
            Cells : Cell_Vectors.Vector renames F.Rows.Constant_Reference (R).Cells;
            Best  : Natural := 0;
         begin
            for C in 1 .. Cells.Last_Index loop
               if Takes_Keyboard (Cells.Element (C))
                 and then (Best = 0 or else abs (C - From.Cell) < abs (Best - From.Cell))
               then
                  Best := C;
               end if;
            end loop;
            if Best > 0 then
               return (R, Best);
            end if;
         end;
      end loop;
      return From;
   end Beside;

   procedure Set_Rows (F : in out Form; Rows : Row_Vectors.Vector) is
      Key    : constant UString := Cell_At (F, F.Focus).Key;
      Listed : constant UString := Cell_At (F, F.Listed).Key;
      Kept   : constant Guikit.Text_Fields.Field_State := F.Edit;
   begin
      F.Rows := Rows;
      F.Hits.Clear;
      F.Listed := Place_Of (F, Listed);
      if F.Listed = Nowhere then
         Guikit.Dropdown.Close (F.List);
      end if;
      declare
         Again : constant Place := Place_Of (F, Key);
      begin
         if Again /= Nowhere and then Takes_Keyboard (Cell_At (F, Again)) then
            F.Focus := Again;
            if Cell_At (F, Again).Kind = Entry_Field and then Cell_At (F, Again).Value = Kept.Text then
               F.Edit := Kept;
            else
               Move_To (F, Again);
            end if;
         else
            Move_To (F, Next_Place (F, Nowhere, Forward => True));
         end if;
      end;
   end Set_Rows;

   procedure Focus_On (F : in out Form; Key : String) is
      Wanted : constant Place := Place_Of (F, To_Unbounded_String (Key));
   begin
      if Wanted /= Nowhere and then Takes_Keyboard (Cell_At (F, Wanted)) then
         Move_To (F, Wanted);
      end if;
   end Focus_On;

   function Focused_Key (F : Form) return String is (To_String (Cell_At (F, F.Focus).Key));

   function In_Text (F : Form) return Boolean is
     (Is_Place (F, F.Focus) and then Cell_At (F, F.Focus).Kind = Entry_Field);

   function Focused_Text (F : Form) return Guikit.Text_Fields.Field_State is (F.Edit);

   procedure Select_Text (F : in out Form; Field : Guikit.Text_Fields.Field_State) is
   begin
      if In_Text (F) then
         F.Edit := (Field with delta Text => F.Edit.Text);
      end if;
   end Select_Text;

   procedure Set_Text (F : in out Form; Text : String) is
   begin
      if In_Text (F) then
         F.Edit := (Text => To_Unbounded_String (Text), Cursor => Text'Length, others => <>);
         F.Rows (F.Focus.Row).Cells (F.Focus.Cell).Value := F.Edit.Text;
         F.Pending :=
           (Kind => Text_Changed, Key => Cell_At (F, F.Focus).Key, Text => F.Edit.Text, others => <>);
      end if;
   end Set_Text;

   function Drawn_Text (F : Form) return Guikit.Text_Fields.Drawn_Field is (F.Drawn);

   function List_Is_Open (F : Form) return Boolean is (F.Listed /= Nowhere);

   procedure Close_List (F : in out Form) is
   begin
      Guikit.Dropdown.Close (F.List);
      F.Listed := Nowhere;
   end Close_List;

   procedure Open_List (F : in out Form; At_Place : Place) is
      Item : constant Cell := Cell_At (F, At_Place);
   begin
      Guikit.Dropdown.Open (F.List, Natural (Item.Options.Length), Item.Chosen);
      if Guikit.Dropdown.Is_Open (F.List) then
         F.Listed := At_Place;
      end if;
   end Open_List;

   --  Take what became of a key or press the open list was given.
   procedure Follow_List (F : in out Form; What : Guikit.Dropdown.Outcome) is
   begin
      if What = Guikit.Dropdown.Chosen then
         F.Pending :=
           (Kind   => Option_Chosen, Key => Cell_At (F, F.Listed).Key,
            Option => Guikit.Dropdown.Highlighted (F.List), others => <>);
      end if;
      if What in Guikit.Dropdown.Chosen | Guikit.Dropdown.Dismissed then
         Close_List (F);
      end if;
   end Follow_List;

   procedure Type_In_List (F : in out Form; Text : String) is
   begin
      if List_Is_Open (F) then
         Guikit.Dropdown.Type_Text (F.List, Cell_At (F, F.Listed).Options, Text);
      end if;
   end Type_In_List;

   procedure Press (F : in out Form; At_Place : Place) is
   begin
      F.Pending := (Kind => Pressed, Key => Cell_At (F, At_Place).Key, others => <>);
   end Press;

   function Handle_Key
     (F         : in out Form;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set) return Boolean
   is
      Shift : constant Boolean := Modifiers (Guikit.Input.Shift_Key);
      Other : constant Boolean :=
        Modifiers (Guikit.Input.Control_Key) or else Modifiers (Guikit.Input.Alt_Key)
        or else Modifiers (Guikit.Input.Meta_Key);
      Item  : constant Cell := Cell_At (F, F.Focus);
   begin
      if List_Is_Open (F) then
         declare
            What : constant Guikit.Dropdown.Outcome := Guikit.Dropdown.Handle_Key (F.List, Key, Modifiers);
         begin
            Follow_List (F, What);
            if What /= Guikit.Dropdown.Ignored then
               return True;
            end if;
         end;
      end if;
      if Item.Kind = Choice and then Guikit.Dropdown.Opens (Key, Modifiers)
        and then Key not in Guikit.Input.Key_Down | Guikit.Input.Key_Up
      then
         Open_List (F, F.Focus);
         return True;
      elsif Other then
         return False;
      elsif Key = Guikit.Input.Key_Tab then
         Close_List (F);
         Move_To (F, Next_Place (F, F.Focus, Forward => not Shift));
         return True;
      elsif Shift then
         return False;
      elsif Item.Kind = Button and then Key in Guikit.Input.Key_Return | Guikit.Input.Key_Space then
         Press (F, F.Focus);
         return True;
      elsif Key in Guikit.Input.Key_Down | Guikit.Input.Key_Up then
         declare
            Target : constant Place := Beside (F, F.Focus, Down => Key = Guikit.Input.Key_Down);
         begin
            if Target /= F.Focus then
               Move_To (F, Target);
            end if;
         end;
         return True;
      elsif Item.Kind /= Entry_Field and then Key in Guikit.Input.Key_Left | Guikit.Input.Key_Right then
         declare
            Target : constant Place := Next_Place (F, F.Focus, Forward => Key = Guikit.Input.Key_Right);
         begin
            if Target.Row = F.Focus.Row then
               Move_To (F, Target);
            end if;
         end;
         return True;
      end if;
      return False;
   end Handle_Key;

   procedure Press_Scrollbar (F : in out Form; X, Y : Integer; Taken : out Boolean) is
   begin
      if List_Is_Open (F) then
         Guikit.Dropdown.Press_Scrollbar (F.List, X, Y, Taken);
      else
         Guikit.Scroll_Bars.Press (F.Bar, X, Y, F.First, Taken);
      end if;
   end Press_Scrollbar;

   procedure Drag_Scrollbar (F : in out Form; Y : Integer) is
   begin
      if List_Is_Open (F) then
         Guikit.Dropdown.Drag_Scrollbar (F.List, Y);
      else
         Guikit.Scroll_Bars.Drag (F.Bar, Y, F.First);
      end if;
   end Drag_Scrollbar;

   function Click (F : in out Form; X, Y : Integer) return Boolean is
   begin
      if List_Is_Open (F) then
         Follow_List (F, Guikit.Dropdown.Click (F.List, X, Y));
         return True;
      end if;
      for Item of F.Hits loop
         if X >= Item.X and then X - Item.X < Item.W and then Y >= Item.Y and then Y - Item.Y < Item.H then
            declare
               Target : constant Cell := Cell_At (F, Item.At_Place);
            begin
               if not Takes_Keyboard (Target) then
                  return False;
               end if;
               if F.Focus /= Item.At_Place then
                  Move_To (F, Item.At_Place);
               end if;
               case Target.Kind is
                  when Choice => Open_List (F, Item.At_Place);
                  when Button => Press (F, Item.At_Place);
                  when others => null;
               end case;
               return True;
            end;
         end if;
      end loop;
      return False;
   end Click;

   --  How many rows scroll, those before the first at the foot.
   function Scrolled_Rows (F : Form) return Natural is
   begin
      return Count : Natural := 0 do
         for Item of F.Rows loop
            exit when Item.At_End;
            Count := Count + 1;
         end loop;
      end return;
   end Scrolled_Rows;

   procedure Scroll (F : in out Form; Rows : Integer) is
      Most : constant Natural := Natural'Max (F.Moving, F.In_View) - F.In_View;
   begin
      if List_Is_Open (F) then
         Guikit.Dropdown.Scroll (F.List, Rows);
      else
         F.First := Integer'Max (0, Integer'Min (Most, F.First + Integer'Max (-10_000, Integer'Min (10_000, Rows))));
      end if;
   end Scroll;

   function Take_Change (F : in out Form) return Change is
   begin
      return Result : constant Change := F.Pending do
         F.Pending := (others => <>);
      end return;
   end Take_Change;

   --  How tall rows From .. To are together.
   function Rows_Height (F : Form; From, To : Natural; Line_Height : Positive) return Natural is
   begin
      return Height : Natural := 0 do
         for R in From .. Natural'Min (To, F.Rows.Last_Index) loop
            Height := Height + Row_Height (Line_Height)
              + (if F.Rows.Constant_Reference (R).Line_Above then Line_Room (Line_Height) else 0);
         end loop;
      end return;
   end Rows_Height;

   function Height_For (Rows : Natural; Lines : Natural; Line_Height : Positive) return Positive is
     (Head_Height (Line_Height) + Rows * Row_Height (Line_Height) + Lines * Line_Room (Line_Height)
      + Foot_Height (Line_Height));

   function Natural_Height (F : Form; Line_Height : Positive) return Natural is
     (Head_Height (Line_Height) + Rows_Height (F, 1, F.Rows.Last_Index, Line_Height) + Foot_Height (Line_Height));

   procedure Build_Frame
     (F             : in out Form;
      Title         : UString;
      Close_Label   : UString;
      X             : Natural;
      Y             : Natural;
      Width         : Natural;
      Height        : Natural;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Line_Height   : Positive;
      Focused       : Boolean;
      Hover_X       : Integer;
      Hover_Y       : Integer;
      Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Has_Glyph     : access function (Codepoint : Natural) return Boolean := null)
   is separate;

end Guikit.Row_Form;
