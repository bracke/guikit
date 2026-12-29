with Ada.Strings.Unbounded;
with Guikit.Widgets;

package body Guikit.Toggle_List is

   use Guikit.Draw;
   use Guikit.Layout;
   use Guikit.Widgets;

   use Ada.Strings.Unbounded;

   function Create
     (Count     : Positive := 4;
      On_Change : Change_Handler := null;
      Box_Size  : Box_Length := 16;
      Spacing   : Natural := 3) return List_State is
   begin
      return List : List_State (Count) do
         List.On_Change := On_Change;
         List.Box_Size := Box_Size;
         List.Spacing := Spacing;
      end return;
   end Create;

   procedure Set_On_Change (List : in out List_State; Handler : Change_Handler) is
   begin
      List.On_Change := Handler;
   end Set_On_Change;

   function Status (List : List_State) return Selection is (List.Values);

   procedure Notify (List : List_State) is
   begin
      if List.On_Change /= null then
         List.On_Change (List.Values);
      end if;
   end Notify;

   procedure Set_Status (List : in out List_State; Values : Selection) is
   begin
      if Values'Length /= List.Count then
         raise Constraint_Error with "wrong number of toggle states";
      elsif List.Values /= Values then
         List.Values := Values;
         Notify (List);
      end if;
   end Set_Status;

   function Get_Checked (List : List_State; Index : Positive) return Boolean is (List.Values (Index));

   procedure Set_Checked (List : in out List_State; Index : Positive; Checked : Boolean) is
   begin
      if List.Values (Index) /= Checked then
         List.Values (Index) := Checked;
         Notify (List);
      end if;
   end Set_Checked;

   procedure Set_Label (List : in out List_State; Index : Positive; Label : String; Tooltip : String := "") is
   begin
      List.Items (Index).Label := To_Unbounded_String (Label);
      List.Items (Index).Tooltip := To_Unbounded_String (Tooltip);
   end Set_Label;

   function Focused_Index (List : List_State) return Natural is (List.Focus);

   procedure Move (List : in out List_State; From : Positive; Forward : Boolean) is
      I : Positive := From;
   begin
      if From > List.Visible then
         return;
      end if;
      while not List.Items (I).Enabled loop
         if Forward then
            exit when I = List.Visible;
            I := I + 1;
         else
            exit when I = 1;
            I := I - 1;
         end if;
      end loop;
      if List.Items (I).Enabled then
         List.Focus := I;
      end if;
   end Move;

   procedure Set_Focus (List : in out List_State; Focused : Boolean) is
   begin
      List.Focus := 0;
      if Focused and then List.Enabled then
         Move (List, 1, True);
      end if;
   end Set_Focus;

   procedure Set_Enabled (List : in out List_State; Enabled : Boolean) is
   begin
      List.Enabled := Enabled;
      if not Enabled then
         List.Focus := 0;
      end if;
   end Set_Enabled;

   procedure Set_Enabled (List : in out List_State; Index : Positive; Enabled : Boolean) is
   begin
      List.Items (Index).Enabled := Enabled;
      if not Enabled and then List.Focus = Index then
         List.Focus := 0;
         Move (List, Index, True);
         if List.Focus = 0 then
            Move (List, Index, False);
         end if;
      end if;
   end Set_Enabled;

   function Handle_Key
     (List : in out List_State; Key : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers) return Boolean
   is
      use Guikit.Input;
   begin
      if List.Focus = 0 or else Modifiers /= No_Modifiers then
         return False;
      end if;
      case Key is
         when Key_Left | Key_Up =>
            if List.Focus > 1 then
               Move (List, List.Focus - 1, False);
            end if;
         when Key_Right | Key_Down =>
            if List.Focus < List.Visible then
               Move (List, List.Focus + 1, True);
            end if;
         when Key_Home => Move (List, 1, True);
         when Key_End => Move (List, List.Visible, False);
         when Key_Space => Set_Checked (List, List.Focus, not List.Values (List.Focus));
         when others => return False;
      end case;
      return True;
   end Handle_Key;

   function Item_Width (Box : Item; Side, Line_Height : Positive; Include_Labels : Boolean) return Positive is
     (if not Include_Labels or else Length (Box.Label) = 0 then Side
      else Saturating_Add
        (Saturating_Add (Side, Scaled (4, Line_Height)),
         Label_Pixel_Width (To_String (Box.Label), Caret_Advance_Width (Line_Height))));

   function Natural_Width
     (List : List_State; Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Include_Labels : Boolean := True) return Natural
   is
      Side : constant Positive := Scaled (List.Box_Size, Line_Height);
      Width : Natural := Saturating_Multiply (List.Count - 1, Scaled (List.Spacing, Line_Height));
   begin
      for Box of List.Items loop
         Width := Saturating_Add (Width, Item_Width (Box, Side, Line_Height, Include_Labels));
      end loop;
      return Width;
   end Natural_Width;

   function Natural_Height
     (List : List_State; Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Include_Labels : Boolean := True) return Positive
   is
      Side : constant Positive := Scaled (List.Box_Size, Line_Height);
   begin
      if Include_Labels and then Side < Line_Height
        and then (for some Box of List.Items => Length (Box.Label) > 0)
      then
         return Line_Height;
      end if;
      return Side;
   end Natural_Height;

   function Contains (List : List_State; Box : Item; X, Y : Integer) return Boolean is
     (X >= Box.Left and then X - Box.Left < Box.Width and then Y >= List.Top and then Y - List.Top < List.Height);

   procedure Build_Frame
     (List          : in out List_State;
      X, Y          : Natural;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Rectangles    : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Accessibility : in out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Line_Height   : Positive := Guikit.Layout.Reference_Line_Height;
      Label         : String := "Toggle";
      Hover_X       : Integer := -1;
      Hover_Y       : Integer := -1;
      Text          : access Guikit.Draw.Text_Command_Vectors.Vector := null;
      Tooltips      : access Guikit.Draw.Tooltip_Command_Vectors.Vector := null)
   is
      Side : constant Positive := Scaled (List.Box_Size, Line_Height);
      Gap  : constant Natural := Scaled (List.Spacing, Line_Height);
      Row_Height : constant Positive := Natural_Height (List, Line_Height, Text /= null);
      Box_Y : constant Natural := Saturating_Add (Y, (Row_Height - Side) / 2);
      Box_H : constant Natural := Clipped_Size (Box_Y, Side, Clip_Height);
      Text_Y : constant Natural := Saturating_Add (Y, (Row_Height - Natural'Min (Row_Height, Line_Height)) / 2);
      Offset : constant Natural := Saturating_Add (Side, Scaled (4, Line_Height));

      --  Resolve focus before emitting any focus ring or accessibility node.
      procedure Layout_Items is
         Left : Natural := X;
      begin
         List.Top := Y;
         List.Height := Clipped_Size (Y, Row_Height, Clip_Height);
         List.Visible := 0;
         for Box of List.Items loop
            exit when Left >= Clip_Width or else Box_H = 0;
            Box.Left := Left;
            Box.Width := Clipped_Size (Left, Item_Width (Box, Side, Line_Height, Text /= null), Clip_Width);
            List.Visible := List.Visible + 1;
            Left := Saturating_Add (Saturating_Add (Left, Box.Width), Gap);
         end loop;
         if List.Focus > List.Visible then
            List.Focus := 0;
            if List.Visible > 0 then
               Move (List, List.Visible, False);
            end if;
         end if;
      end Layout_Items;

      function Units (N : Natural) return Natural is
        (Natural (Long_Long_Integer (Side) * Long_Long_Integer (N) / 16));

      procedure Draw_Check (Left : Natural) is
         Stroke : constant Positive := Units (2);
      begin
         for I in 0 .. 8 loop
            declare
               CX : constant Natural := Saturating_Add (Left, Units (3 + I));
               CY : constant Natural := Saturating_Add (Box_Y, Units (10 - abs (I - 3)));
            begin
               if CX < Clip_Width and then CY < Clip_Height then
                  Rectangles.Append
                    (Rectangle_Command'(CX, CY, Clipped_Size (CX, Stroke, Clip_Width),
                                        Clipped_Size (CY, Stroke, Clip_Height), Input_Color));
               end if;
            end;
         end loop;
      end Draw_Check;
   begin
      Layout_Items;
      for I in 1 .. List.Visible loop
         declare
            Box : Item renames List.Items (I);
            Left : constant Natural := Box.Left;
            Enabled : constant Boolean := List.Enabled and then Box.Enabled;
            W : constant Natural := Clipped_Size (Left, Side, Clip_Width);
            Hovered : constant Boolean := Enabled and then Contains (List, Box, Hover_X, Hover_Y);
         begin
            Rectangles.Append
              (Rectangle_Command'
                 (Left, Box_Y, W, Box_H,
                  (if List.Values (I) then (if Enabled then Accent_Blue_Color else Disabled_Text_Color)
                   elsif Hovered then Hover_Color else Input_Color)));
            Draw_Border
              (Rectangles, Clip_Width, Clip_Height, Left, Box_Y, Side, Side,
               (if Hovered then Text_Color elsif Enabled then Muted_Text_Color else Disabled_Text_Color));
            if List.Values (I) then
               Draw_Check (Left);
            end if;
            if List.Focus = I then
               Draw_Focus_Ring (Rectangles, Clip_Width, Clip_Height, Left, Box_Y, Side, Side);
               if Hovered then
                  Draw_Border (Rectangles, Clip_Width, Clip_Height, Left + 1, Box_Y + 1,
                               Side - 2, Side - 2, Text_Color);
               end if;
            end if;
            if Text /= null and then Box.Width > Offset and then Text_Y < Clip_Height then
               Text.Append
                 (Text_Command'
                    (X => Left + Offset, Y => Text_Y, Width => Box.Width - Offset,
                     Height => Clipped_Size (Text_Y, Line_Height, Clip_Height), Text => Box.Label,
                     Clip_Bottom => Y + List.Height,
                     Color => (if Enabled then Text_Color else Disabled_Text_Color), others => <>));
            end if;
            if Tooltips /= null and then Length (Box.Tooltip) > 0 then
               Tooltips.Append (Tooltip_Command'(Left, Y, Box.Width, List.Height, Box.Tooltip));
            end if;
            Accessibility.Append
              (Accessibility_Node'
                 (Role => Role_Check_Box, X => Left, Y => Y, Width => Box.Width, Height => List.Height,
                  Name => (if Length (Box.Label) > 0 then Box.Label else To_Unbounded_String (Label & I'Image)),
                  Description => Box.Tooltip, Enabled => Enabled, Focused => List.Focus = I,
                  Selected => List.Values (I)));
         end;
      end loop;
   end Build_Frame;

   function Click (List : in out List_State; X, Y : Integer) return Natural is
   begin
      if List.Enabled then
         for I in 1 .. List.Visible loop
            if List.Items (I).Enabled and then Contains (List, List.Items (I), X, Y) then
               List.Focus := I;
               Set_Checked (List, I, not List.Values (I));
               return I;
            end if;
         end loop;
      end if;
      return 0;
   end Click;

end Guikit.Toggle_List;
