with Guikit.Text_Fields;
with Guikit.Utf8;

package body Guikit.Widgets is

   use Ada.Strings.Unbounded;
   use Guikit.Draw;

   --  Saturating sum: never overflows past Natural'Last.
   function Saturating_Add (Left : Natural; Right : Natural) return Natural is
   begin
      if Left > Natural'Last - Right then
         return Natural'Last;
      else
         return Left + Right;
      end if;
   end Saturating_Add;

   --  Saturating product: never overflows past Natural'Last.
   function Saturating_Mul (Value : Natural; Factor : Natural) return Natural is
   begin
      if Factor = 0 then
         return 0;
      elsif Value > Natural'Last / Factor then
         return Natural'Last;
      else
         return Value * Factor;
      end if;
   end Saturating_Mul;

   function Fitted_Text (Text : UString; Capacity : Natural) return UString is
     (Ada.Strings.Unbounded.To_Unbounded_String
        (Guikit.Utf8.Fit_With_Ellipsis (Ada.Strings.Unbounded.To_String (Text), Capacity)));

   --  Append one rectangle, clipped to the window bounds and dropped when empty.
   procedure Add_Clipped_Rect
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Color       : Render_Color)
   is
      Draw_W : constant Natural := Clipped_Size (X, Width, Clip_Width);
      Draw_H : constant Natural := Clipped_Size (Y, Height, Clip_Height);
   begin
      if Draw_W > 0 and then Draw_H > 0 then
         Rectangles.Append
           (Rectangle_Command'
              (X      => X,
               Y      => Y,
               Width  => Draw_W,
               Height => Draw_H,
               Color  => Color));
      end if;
   end Add_Clipped_Rect;

   --  Append a one-pixel border (top, left, bottom, right) around a box.
   procedure Add_Border
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Color       : Render_Color) is
   begin
      if Width = 0 or else Height = 0 then
         return;
      end if;

      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, Width, 1, Color);
      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, 1, Height, Color);
      Add_Clipped_Rect
        (Rectangles, Clip_Width, Clip_Height, X, Saturating_Add (Y, Height - 1), Width, 1, Color);
      Add_Clipped_Rect
        (Rectangles, Clip_Width, Clip_Height, Saturating_Add (X, Width - 1), Y, 1, Height, Color);
   end Add_Border;

   procedure Draw_Border
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Color       : Render_Color) is
   begin
      Add_Border (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Color);
   end Draw_Border;

   procedure Draw_Meter
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Filled_Num  : Long_Long_Integer;
      Filled_Den  : Long_Long_Integer;
      Warning     : Boolean := False)
   is
      Fill_W : Natural;
   begin
      if Width = 0 or else Height = 0 then
         return;
      end if;

      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Input_Color);

      if Filled_Den <= 0 then
         Fill_W := Width;
      elsif Filled_Num <= 0 then
         Fill_W := 0;
      elsif Filled_Num >= Filled_Den then
         Fill_W := Width;
      else
         declare
            --  Num * Width can pass Long_Long_Integer'Last for a huge volume
            --  (a saturated capacity); halving both keeps the ratio and lets
            --  the product fit. Den > Num throughout, so Den stays positive.
            Num : Long_Long_Integer := Filled_Num;
            Den : Long_Long_Integer := Filled_Den;
         begin
            while Num > Long_Long_Integer'Last / Long_Long_Integer (Width) loop
               Num := Num / 2;
               Den := Den / 2;
            end loop;
            declare
               Scaled : constant Long_Long_Integer := Num * Long_Long_Integer (Width) / Den;
            begin
               Fill_W :=
                 (if Scaled >= Long_Long_Integer (Width) then Width
                  elsif Scaled <= 0 then 0
                  else Natural (Scaled));
            end;
         end;
      end if;

      if Fill_W > 0 then
         Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, Fill_W, Height,
            (if Warning then Error_Text_Color else Selection_Color));
      end if;
   end Draw_Meter;

   procedure Draw_Focus_Ring
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural) is
   begin
      if Width = 0 or else Height = 0 then
         return;
      end if;

      Add_Border (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Selection_Color);
      if X > 0 and then Y > 0 then
         Add_Border
           (Rectangles,
            Clip_Width,
            Clip_Height,
            X - 1,
            Y - 1,
            Saturating_Add (Width, 2),
            Saturating_Add (Height, 2),
            Selection_Color);
      end if;
   end Draw_Focus_Ring;

   procedure Draw_Drop_Shadow
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive)
   is
      Shadow_Offset : constant Natural := Guikit.Layout.Scaled (3, Line_Height);
      Band_Step     : constant Natural := Guikit.Layout.Scaled (2, Line_Height);
      Bands         : constant Positive := 4;
   begin
      if Width = 0 or else Height = 0 then
         return;
      end if;

      --  Nested L-shaped bands of the same translucent colour, each reaching
      --  one step further out. They overlap most at the box edge and least at
      --  the rim, so the shadow fades out instead of ending in a hard line --
      --  and is wide enough to read against a dark, dimmed backdrop, where the
      --  former three-pixel band could not be seen at all.
      for Band in 1 .. Bands loop
         declare
            Reach : constant Natural := Band * Band_Step;
         begin
            --  Below the box, running on past its right edge to meet the
            --  vertical band, so the corner is filled once per band.
            Add_Clipped_Rect
              (Rectangles, Clip_Width, Clip_Height,
               Saturating_Add (X, Shadow_Offset), Saturating_Add (Y, Height),
               (if Width > Shadow_Offset then Width - Shadow_Offset else 0) + Reach, Reach,
               Shadow_Color);
            Add_Clipped_Rect
              (Rectangles, Clip_Width, Clip_Height,
               Saturating_Add (X, Width), Saturating_Add (Y, Shadow_Offset),
               Reach, (if Height > Shadow_Offset then Height - Shadow_Offset else 0),
               Shadow_Color);
         end;
      end loop;
   end Draw_Drop_Shadow;

   procedure Draw_Close_Button
     (Rectangles    : in out Rectangle_Command_Vectors.Vector;
      Text          : in out Text_Command_Vectors.Vector;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Button_X      : Natural;
      Button_Y      : Natural;
      Button_Width  : Natural;
      Button_Height : Natural;
      Line_Height   : Positive;
      Hovered       : Boolean := False;
      Pressed       : Boolean := False)
   is
      --  U+00D7 (times): it sits on the math axis and so centres in the
      --  button, where a lowercase "x" sits low.
      Cross  : constant UString :=
        Ada.Strings.Unbounded.To_Unbounded_String (Character'Val (16#C3#) & Character'Val (16#97#));
      Cell_W : constant Natural := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Left   : constant Natural :=
        Saturating_Add (Button_X, (if Button_Width > Cell_W then (Button_Width - Cell_W) / 2 else 0));
      Top    : constant Natural :=
        Saturating_Add (Button_Y, (if Button_Height > Line_Height then (Button_Height - Line_Height) / 2 else 0));
      Draw_W : constant Natural := Clipped_Size (Left, Cell_W, Clip_Width);
      Draw_H : constant Natural := Clipped_Size (Top, Line_Height, Clip_Height);
   begin
      Add_Clipped_Rect
        (Rectangles, Clip_Width, Clip_Height, Button_X, Button_Y, Button_Width, Button_Height,
         (if Pressed then Pressed_Color elsif Hovered then Hover_Color else Pane_Color));
      Add_Border
        (Rectangles, Clip_Width, Clip_Height, Button_X, Button_Y, Button_Width, Button_Height, Border_Color);

      if Draw_W > 0 and then Draw_H > 0 then
         Text.Append
           (Text_Command'
              (X            => Left,
               Y            => Top,
               Width        => Draw_W,
               Height       => Draw_H,
               Text         => Cross,
               Color        => Text_Color,
               --  Centred in its box: a lone symbol is otherwise placed on
               --  the baseline and sits off centre.
               Scale_To_Box => True,
               others       => <>));
      end if;
   end Draw_Close_Button;

   procedure Draw_Scrollbar
     (Rectangles   : in out Rectangle_Command_Vectors.Vector;
      Clip_Width   : Natural;
      Clip_Height  : Natural;
      Track_X      : Natural;
      Track_Y      : Natural;
      Track_Length : Natural;
      Thumb        : Guikit.Layout.Scrollbar_Thumb;
      Line_Height  : Positive;
      Room         : Natural := Natural'Last;
      Across       : Boolean := False)
   is
      Width   : constant Natural := Natural'Min (Room, Guikit.Layout.Scrollbar_Width (Line_Height));
      --  The thumb stands in from the track's sides, so the bar reads as a
      --  slim handle in a quiet groove and not as a solid column.
      Inset   : constant Natural := (if Width >= 8 then 2 elsif Width >= 4 then 1 else 0);
      Thumb_W : constant Natural := Width - 2 * Inset;
      Middle  : constant Natural := Saturating_Add (Thumb.Offset, Thumb.Length / 2);

      --  A box Along pixels down the track (along it, when across) and Beside
      --  pixels in from its side.
      procedure Add (Along, Beside, Length, Thickness : Natural; Color : Render_Color) is
      begin
         if Across then
            Add_Clipped_Rect
              (Rectangles, Clip_Width, Clip_Height,
               Saturating_Add (Track_X, Along), Saturating_Add (Track_Y, Beside), Length, Thickness, Color);
         else
            Add_Clipped_Rect
              (Rectangles, Clip_Width, Clip_Height,
               Saturating_Add (Track_X, Beside), Saturating_Add (Track_Y, Along), Thickness, Length, Color);
         end if;
      end Add;
   begin
      Add (0, 0, Track_Length, Width, Pane_Color);
      Add (Thumb.Offset, Inset, Thumb.Length, Thumb_W, Accent_Gray_Color);
      if Thumb_W > 2 and then Thumb.Length >= 7 then
         Add (Middle - 2, Inset + 1, 1, Thumb_W - 2, Muted_Text_Color);
         Add (Middle, Inset + 1, 1, Thumb_W - 2, Muted_Text_Color);
         Add (Saturating_Add (Middle, 2), Inset + 1, 1, Thumb_W - 2, Muted_Text_Color);
      end if;
   end Draw_Scrollbar;

   procedure Draw_Menu_Panel
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural) is
   begin
      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Pane_Color);
      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, Width, 1, Border_Color);
      if Height > 0 then
         Add_Clipped_Rect
           (Rectangles, Clip_Width, Clip_Height, X, Saturating_Add (Y, Height - 1), Width, 1, Border_Color);
      end if;
      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, 1, Height, Border_Color);
      if Width > 0 then
         Add_Clipped_Rect
           (Rectangles, Clip_Width, Clip_Height, Saturating_Add (X, Width - 1), Y, 1, Height, Border_Color);
      end if;
   end Draw_Menu_Panel;

   procedure Draw_Input_Field
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Active      : Boolean := False;
      Valid       : Boolean := True) is
   begin
      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height,
         (if Valid then Input_Color else Input_Error_Color));
      Add_Border (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height,
         (if Active then Selection_Color else Border_Color));
   end Draw_Input_Field;

   procedure Draw_Menu_Row
     (Rectangles      : in out Rectangle_Command_Vectors.Vector;
      Text            : in out Text_Command_Vectors.Vector;
      Clip_Width      : Natural;
      Clip_Height     : Natural;
      Row_X           : Natural;
      Row_Y           : Natural;
      Row_Width       : Natural;
      Row_Height      : Natural;
      Is_Separator    : Boolean;
      Separator_X     : Natural;
      Separator_Y     : Natural;
      Separator_Width : Natural;
      Highlight       : Boolean;
      Label_X         : Natural;
      Label_Y         : Natural;
      Label_Width     : Natural;
      Label_Height    : Natural;
      Label_Text      : UString;
      Label_Truncated : Boolean;
      Shortcut_X      : Natural := 0;
      Shortcut_Width  : Natural := 0;
      Shortcut_Text   : UString := Ada.Strings.Unbounded.Null_Unbounded_String;
      Pressed         : Boolean := False;
      Enabled         : Boolean := True)
   is
      Draw_W : constant Natural := Clipped_Size (Label_X, Label_Width, Clip_Width);
      Draw_H : constant Natural := Clipped_Size (Label_Y, Label_Height, Clip_Height);
      Keys_W : constant Natural := Clipped_Size (Shortcut_X, Shortcut_Width, Clip_Width);
   begin
      if Is_Separator then
         Add_Clipped_Rect
           (Rectangles, Clip_Width, Clip_Height, Separator_X, Separator_Y, Separator_Width, 1, Border_Color);
         return;
      end if;

      if Highlight then
         Add_Clipped_Rect
           (Rectangles, Clip_Width, Clip_Height, Row_X, Row_Y, Row_Width, Row_Height,
            (if Pressed and then Enabled then Pressed_Color else Hover_Color));
      end if;

      if Draw_W > 0
        and then Draw_H > 0
        and then Ada.Strings.Unbounded.Length (Label_Text) > 0
      then
         Text.Append
           (Text_Command'
              (X            => Label_X,
               Y            => Label_Y,
               Width        => Draw_W,
               Height       => Draw_H,
               Text         => Label_Text,
               Color        => (if Enabled then Text_Color else Disabled_Text_Color),
               Truncated    => Label_Truncated,
               others       => <>));
      end if;

      if Keys_W > 0 and then Draw_H > 0 and then Ada.Strings.Unbounded.Length (Shortcut_Text) > 0 then
         Text.Append
           (Text_Command'
              (X      => Shortcut_X,
               Y      => Label_Y,
               Width  => Keys_W,
               Height => Draw_H,
               Text   => Shortcut_Text,
               Color  => (if Enabled then Muted_Text_Color else Disabled_Text_Color),
               others => <>));
      end if;
   end Draw_Menu_Row;

   procedure Draw_Palette_Row
     (Rectangles            : in out Rectangle_Command_Vectors.Vector;
      Text                  : in out Text_Command_Vectors.Vector;
      Clip_Width            : Natural;
      Clip_Height           : Natural;
      Row_X                 : Natural;
      Row_Y                 : Natural;
      Row_Width             : Natural;
      Row_Height            : Natural;
      Background_Color      : Render_Color;
      Selected              : Boolean;
      Accent_Color          : Render_Color;
      Label_X               : Natural;
      Label_Y               : Natural;
      Label_Width           : Natural;
      Label_Height          : Natural;
      Label_Text            : UString;
      Label_Truncated       : Boolean;
      Label_Color           : Render_Color;
      Shortcut_X            : Natural;
      Shortcut_Width        : Natural;
      Shortcut_Text         : UString;
      Shortcut_Truncated    : Boolean;
      Shortcut_Color        : Render_Color;
      Description_Y         : Natural;
      Description_Width     : Natural;
      Description_Height    : Natural;
      Description_Text      : UString;
      Description_Truncated : Boolean;
      Line_Height           : Positive)
   is
      procedure Emit_Text
        (X         : Natural;
         Y         : Natural;
         W         : Natural;
         H         : Natural;
         Content   : UString;
         Color     : Render_Color;
         Truncated : Boolean)
      is
         Draw_W : constant Natural := Clipped_Size (X, W, Clip_Width);
         Draw_H : constant Natural := Clipped_Size (Y, H, Clip_Height);
      begin
         if Draw_W > 0
           and then Draw_H > 0
           and then Ada.Strings.Unbounded.Length (Content) > 0
         then
            Text.Append
              (Text_Command'
                 (X            => X,
                  Y            => Y,
                  Width        => Draw_W,
                  Height       => Draw_H,
                  Text         => Content,
                  Color        => Color,
                  Truncated    => Truncated,
                  others       => <>));
         end if;
      end Emit_Text;
   begin
      Add_Clipped_Rect
        (Rectangles, Clip_Width, Clip_Height, Row_X, Row_Y, Row_Width, Row_Height, Background_Color);
      if Selected then
         Add_Clipped_Rect
           (Rectangles, Clip_Width, Clip_Height,
            Row_X, Row_Y, Natural'Min (Guikit.Layout.Scaled (3, Line_Height), Row_Width), Row_Height, Accent_Color);
      end if;

      Emit_Text (Label_X, Label_Y, Label_Width, Label_Height, Label_Text, Label_Color, Label_Truncated);
      if Shortcut_Width > 0 then
         Emit_Text
           (Shortcut_X, Label_Y, Shortcut_Width, Label_Height, Shortcut_Text, Shortcut_Color, Shortcut_Truncated);
      end if;
      if Description_Width > 0 and then Description_Height > 0 then
         Emit_Text
           (Label_X, Description_Y, Description_Width, Description_Height,
            Description_Text, Muted_Text_Color, Description_Truncated);
      end if;
   end Draw_Palette_Row;

   procedure Draw_Toggle
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Is_On       : Boolean)
   is
      Knob_Pad  : constant Natural := Natural'Max (1, Height / 8);
      Knob_Size : constant Natural :=
        (if Height > 2 * Knob_Pad then Height - 2 * Knob_Pad else Height);
      Knob_X    : constant Natural :=
        (if Is_On and then Width > Knob_Pad + Knob_Size
         then Saturating_Add (X, Width - Knob_Pad - Knob_Size)
         else Saturating_Add (X, Knob_Pad));
   begin
      Add_Clipped_Rect
        (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height,
         (if Is_On then Accent_Blue_Color else Input_Color));
      Add_Border (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Muted_Text_Color);
      --  Muted text is the faintest colour that clears 3:1 against a panel in
      --  every theme, so it is the border. Off, the knob takes it too, so the off state reads by
      --  shape against any track fill instead of vanishing into it.
      Add_Clipped_Rect
        (Rectangles, Clip_Width, Clip_Height,
         Knob_X, Saturating_Add (Y, Knob_Pad), Knob_Size, Knob_Size,
         (if Is_On then Input_Color else Muted_Text_Color));
   end Draw_Toggle;

   procedure Draw_Number_Stepper
     (Rectangles      : in out Rectangle_Command_Vectors.Vector;
      Text            : in out Text_Command_Vectors.Vector;
      Clip_Width      : Natural;
      Clip_Height     : Natural;
      Box_Y           : Natural;
      Box_Height      : Natural;
      Text_Y          : Natural;
      Text_Height     : Natural;
      Value_X         : Natural;
      Value_Width     : Natural;
      Value_Text      : UString;
      Down_X          : Natural;
      Up_X            : Natural;
      Button_Width    : Natural;
      Decrement_Label : UString;
      Increment_Label : UString)
   is
      Padding : constant Natural := Guikit.Layout.Field_Padding (Positive'Max (1, Text_Height));

      --  Centred: a step button's one sign stands in the middle of its box;
      --  the value starts at the padding as typed text does.
      procedure Box (X : Natural; Width : Natural; Label : UString; Centred : Boolean := False) is
         Label_W : constant Natural :=
           Guikit.Utf8.Display_Units (Ada.Strings.Unbounded.To_String (Label))
           * Guikit.Layout.Caret_Advance_Width (Positive'Max (1, Text_Height));
         Text_X  : constant Natural :=
           (if Centred and then Width > Label_W then Saturating_Add (X, (Width - Label_W) / 2)
            else Saturating_Add (X, Padding));
         Field_W : constant Natural :=
           (if Centred and then Width > Label_W then Label_W
            elsif Width > 2 * Padding then Width - 2 * Padding else 0);
         Draw_W  : constant Natural := Clipped_Size (Text_X, Field_W, Clip_Width);
         Draw_H  : constant Natural := Clipped_Size (Text_Y, Text_Height, Clip_Height);
      begin
         Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Box_Y, Width, Box_Height, Input_Color);
         Add_Border (Rectangles, Clip_Width, Clip_Height, X, Box_Y, Width, Box_Height, Border_Color);
         if Draw_W > 0
           and then Draw_H > 0
           and then Ada.Strings.Unbounded.Length (Label) > 0
         then
            Text.Append
              (Text_Command'
                 (X            => Text_X,
                  Y            => Text_Y,
                  Width        => Draw_W,
                  Height       => Draw_H,
                  Text         => Label,
                  Color        => Text_Color,
                  others       => <>));
         end if;
      end Box;
   begin
      Box (Value_X, Value_Width, Value_Text);
      Box (Down_X, Button_Width, Decrement_Label, Centred => True);
      Box (Up_X, Button_Width, Increment_Label, Centred => True);
   end Draw_Number_Stepper;

   procedure Draw_Button
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Text        : in out Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Room_Width  : Natural;
      Room_Height : Natural;
      Label       : UString;
      Line_Height : Positive;
      Hovered     : Boolean := False;
      Pressed     : Boolean := False;
      On          : Boolean := False;
      Enabled     : Boolean := True)
   is
      use type UString;
      Name    : constant String := Ada.Strings.Unbounded.To_String (Label);
      Cell    : constant Positive := Positive'Max (1, Guikit.Layout.Caret_Advance_Width (Line_Height));
      Width   : constant Natural := Natural'Min (Room_Width, Guikit.Layout.Button_Width (Name, Line_Height));
      Height  : constant Natural := Natural'Min (Room_Height, Guikit.Layout.Button_Height (Line_Height));
      --  The room beside the label is what its width has over an empty label's.
      Sides   : constant Natural := Guikit.Layout.Button_Width ("", Line_Height);
      Shown   : constant UString :=
        Fitted_Text (Label, (if Width > Sides then (Width - Sides) / Cell else 0));
      Label_W : constant Natural :=
        Guikit.Layout.Label_Pixel_Width (Ada.Strings.Unbounded.To_String (Shown), Cell);
      Label_X : constant Natural :=
        Saturating_Add (X, (if Width > Label_W then (Width - Label_W) / 2 else 0));
      Label_Y : constant Natural :=
        Saturating_Add (Y, (if Height > Line_Height then (Height - Line_Height) / 2 else 0));
      Draw_W  : constant Natural := Clipped_Size (Label_X, Label_W, Clip_Width);
      Draw_H  : constant Natural := Clipped_Size (Label_Y, Natural'Min (Line_Height, Height), Clip_Height);
   begin
      Add_Clipped_Rect
        (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height,
         (if not Enabled then Input_Color
          elsif On or else Pressed then Pressed_Color
          elsif Hovered then Hover_Color
          else Input_Color));
      Add_Border (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Border_Color);
      if Draw_W > 0 and then Draw_H > 0 then
         Text.Append
           (Text_Command'
              (X         => Label_X,
               Y         => Label_Y,
               Width     => Draw_W,
               Height    => Draw_H,
               Text      => Shown,
               Color     => (if Enabled then Text_Color else Disabled_Text_Color),
               Truncated => Shown /= Label,
               others    => <>));
      end if;
   end Draw_Button;

   procedure Draw_Toolbar_Button
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Area        : Guikit.Layout.Toolbar_Button_Area;
      Hovered     : Boolean := False;
      Pressed     : Boolean := False;
      On          : Boolean := False) is
   begin
      if (Pressed or else On or else Hovered) and then Area.Width > 0 and then Area.Height > 0 then
         Add_Clipped_Rect
           (Rectangles, Clip_Width, Clip_Height, Area.X, Area.Y, Area.Width, Area.Height,
            (if Pressed then Pressed_Color elsif On then Selection_Color else Hover_Color));
         Add_Border
           (Rectangles, Clip_Width, Clip_Height, Area.X, Area.Y, Area.Width, Area.Height, Border_Color);
      end if;
   end Draw_Toolbar_Button;

   procedure Draw_Toolbar_Divider
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Bar_Y       : Natural;
      Bar_Height  : Natural)
   is
      Tall : constant Natural := Natural'Max (1, Bar_Height / 3);
   begin
      if Bar_Height > 0 then
         Add_Clipped_Rect
           (Rectangles, Clip_Width, Clip_Height, X,
            Saturating_Add (Bar_Y, (Bar_Height - Tall) / 2),
            1, Tall, Border_Color);
      end if;
   end Draw_Toolbar_Divider;

   procedure Draw_Match
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Current     : Boolean;
      Line_Height : Positive)
   is
      Thick : constant Positive := Guikit.Layout.Scaled (1, Line_Height);

      procedure Fill (At_X, At_Y, W, H : Natural; Color : Render_Color) is
      begin
         Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, At_X, At_Y, W, H, Color);
      end Fill;
   begin
      Fill (X, Y, Width, Line_Height, Syntax_Match_Color);
      if Current then
         Fill (X, Y, Width, Thick, Accent_Orange_Color);
         Fill (X, Y + Line_Height - Thick, Width, Thick, Accent_Orange_Color);
         Fill (X, Y, Thick, Line_Height, Accent_Orange_Color);
         Fill (X + Width - Natural'Min (Width, Thick), Y, Thick, Line_Height, Accent_Orange_Color);
      end if;
   end Draw_Match;

   procedure Draw_Field_Caret
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Caret_X     : Natural;
      Line_Height : Positive)
   is
      Thick   : constant Natural := Guikit.Layout.Caret_Width (Line_Height);
      Max_X   : constant Natural := (if Width > Thick then Saturating_Add (X, Width - Thick) else X);
      --  As high as the font's box, inside the field's border.
      Caret_H : constant Natural :=
        Natural'Min
          ((if Height > 2 then Height - 2 else Height), Natural'Max (1, Saturating_Mul (Line_Height, 4) / 5));
      Centre  : constant Natural := (if Height > Caret_H then (Height - Caret_H) / 2 else 0);
   begin
      if Width > 0 and then Caret_H > 4 then
         --  Letters stand in the lower part of their cell: a caret in the
         --  middle of the box would float above them.
         Draw_Caret
           (Rectangles, Clip_Width, Clip_Height,
            X           => Natural'Min (Caret_X, Max_X),
            Y           =>
              Natural'Min
                (Saturating_Add (Y, Centre + Line_Height / 8),
                 (if Height > Caret_H then Saturating_Add (Y, Height - Caret_H) else Y)),
            Height      => Caret_H,
            Line_Height => Line_Height);
      end if;
   end Draw_Field_Caret;

   procedure Draw_Field_State
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Caret_X     : Natural;
      Line_Height : Positive;
      Focused     : Boolean := False;
      Hovered     : Boolean := False;
      Pressed     : Boolean := False;
      Valid       : Boolean := True) is
   begin
      if Focused or else not Valid then
         Add_Border
           (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height,
            (if Valid then Border_Color else Input_Error_Color));
      elsif Hovered then
         Add_Border (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Hover_Color);
      end if;
      if Pressed then
         Add_Border (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Pressed_Color);
      end if;
      if Focused then
         Draw_Focus_Ring (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height);
         Draw_Field_Caret (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Caret_X, Line_Height);
      end if;
   end Draw_Field_State;

   procedure Draw_Field_Selection
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Content     : String;
      From        : Natural;
      To          : Natural;
      Skip_Bytes  : Natural;
      Line_Height : Positive;
      Has_Glyph   : access function (Codepoint : Natural) return Boolean := null)
   is
      Skip  : constant Natural := Natural'Min (Skip_Bytes, Content'Length);
      Shown : constant String := Content (Content'First + Skip .. Content'Last);

      --  Where the caret would stand at Offset into the whole text.
      function Edge (Offset : Natural) return Natural is
        (Guikit.Text_Fields.Caret_X
           (Shown, (if Offset > Skip then Offset - Skip else 0), Width, Line_Height,
            Caret_Width => 0, Has_Glyph => Has_Glyph));

      X1   : constant Natural := Edge (From);
      X2   : constant Natural := Edge (To);
      Left : constant Natural := Natural'Min (X1, X2);
   begin
      if From /= To and then X1 /= X2 then
         Draw_Text_Selection
           (Rectangles, Clip_Width, Clip_Height, Saturating_Add (X, Left), Y,
            Natural'Max (X1, X2) - Left, Height);
      end if;
   end Draw_Field_Selection;

   procedure Draw_Search_Field
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Text        : in out Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Text_X      : Natural;
      Text_Width  : Natural;
      Count_Width : Natural;
      Content     : String;
      Cursor      : Natural;
      Placeholder : String;
      Count       : String;
      Line_Height : Positive;
      Focused     : Boolean := False;
      Hovered     : Boolean := False;
      Pressed     : Boolean := False;
      Selected_From : Natural := 0;
      Selected_To   : Natural := 0;
      Found         : Boolean := True)
   is
      Cell_W : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
      View   : constant Guikit.Text_Fields.View :=
        (if Focused
         then Guikit.Text_Fields.View_Of
                (Content, Cursor, Text_Width, Line_Height, Guikit.Layout.Caret_Width (Line_Height))
         else (others => <>));

      --  One piece of the row, cut to its room unless a bidi cut places it.
      procedure Write
        (At_X, Room  : Natural;
         Piece       : String;
         Color       : Render_Color;
         Cut_Columns : Natural := Auto_Cut)
      is
         Text_H : constant Natural := Natural'Min (Line_Height, Height);
         At_Y   : constant Natural := Saturating_Add (Y, (Height - Text_H) / 2);
         Room_W : constant Natural := Clipped_Size (At_X, Room, Clip_Width);
         Room_H : constant Natural := Clipped_Size (At_Y, Text_H, Clip_Height);
         Whole  : constant UString := To_Unbounded_String (Piece);
         Shown  : constant UString :=
           (if Cut_Columns = Auto_Cut then Fitted_Text (Whole, Room_W / Cell_W) else Whole);
      begin
         if Room_W > 0 and then Room_H > 0 and then Length (Shown) > 0 then
            Text.Append
              (Text_Command'
                 (X           => At_X,
                  Y           => At_Y,
                  Width       => Room_W,
                  Height      => Room_H,
                  Text        => Shown,
                  Color       => Color,
                  Truncated   => Shown /= Whole,
                  Cut_Columns => Cut_Columns,
                  others      => <>));
         end if;
      end Write;
   begin
      Draw_Input_Field (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height);
      if Content = "" then
         Write (Text_X, Text_Width, Placeholder, Muted_Text_Color);
      else
         if Focused then
            Draw_Field_Selection
              (Rectangles, Clip_Width, Clip_Height, Text_X,
               Saturating_Add (Y, (Height - Natural'Min (Line_Height, Height)) / 2),
               Text_Width, Natural'Min (Line_Height, Height),
               Content, Selected_From, Selected_To, View.Skip_Bytes, Line_Height);
         end if;
         Write
           (Text_X, Text_Width, Content (Content'First + View.Skip_Bytes .. Content'Last),
            (if Found then Text_Color else Error_Text_Color), View.Cut_Columns);
         declare
            Wide : constant Natural := Natural'Min (Count_Width, Guikit.Layout.Label_Pixel_Width (Count, Cell_W));
         begin
            Write (Saturating_Add (Text_X, Text_Width + Count_Width - Wide), Wide, Count,
                   (if Found then Muted_Text_Color else Error_Text_Color));
         end;
      end if;
      Draw_Field_State
        (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height,
         Caret_X     => Saturating_Add (Text_X, View.Caret_X),
         Line_Height => Line_Height,
         Focused     => Focused,
         Hovered     => Hovered,
         Pressed     => Pressed);
   end Draw_Search_Field;

   procedure Draw_Hover_Tooltip
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Text        : in out Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Pointer_X   : Natural;
      Pointer_Y   : Natural;
      Label       : String;
      Line_Height : Positive)
   is
      use Guikit.Layout;

      Cell_W    : constant Positive := Caret_Advance_Width (Line_Height);
      Padding   : constant Natural := Tooltip_Padding (Line_Height);
      --  Letters fill less of a row than its height: a little more above and
      --  below than beside reads as even.
      Padding_V : constant Natural := Natural'Max (Padding, Line_Height / 3 + Scaled (2, Line_Height));
      Margin    : constant Natural := Tooltip_Margin (Line_Height);

      --  One side of the rule: after the pointer, before it, or clamped.
      function Placed (Pointer, Size, Gap, Room : Natural) return Natural is
         After : constant Natural := Saturating_Add (Pointer, Gap);
      begin
         return
           (if Room > Margin and then Saturating_Add (After, Size) <= Room - Margin then After
            elsif Pointer >= Saturating_Add (Saturating_Add (Size, Gap), Margin) then Pointer - Size - Gap
            elsif Room > Saturating_Add (Size, Margin) then Natural'Min (Pointer, Room - Size - Margin)
            else 0);
      end Placed;

      Rows  : Natural := 0;
      Units : Natural := 0;

      --  Every row of the label, first to last.
      procedure For_Rows (Each : not null access procedure (Row : String)) is
         First : Integer := Label'First;
      begin
         for Index in Label'Range loop
            if Label (Index) = ASCII.LF then
               Each (Label (First .. Index - 1));
               First := Index + 1;
            end if;
         end loop;
         Each (Label (First .. Label'Last));
      end For_Rows;

      procedure Measure (Row : String) is
      begin
         Rows := Rows + 1;
         Units := Natural'Max (Units, Guikit.Utf8.Display_Units (Row));
      end Measure;
   begin
      For_Rows (Measure'Access);
      declare
         Text_W : constant Natural := Saturating_Mul (Units, Cell_W);
         Box_W  : constant Natural := Saturating_Add (Text_W, 2 * Padding);
         Box_H  : constant Natural := Saturating_Add (Saturating_Mul (Rows, Line_Height), 2 * Padding_V);
         Box_X  : constant Natural := Placed (Pointer_X, Box_W, Scaled (12, Line_Height), Clip_Width);
         Box_Y  : constant Natural := Placed (Pointer_Y, Box_H, Scaled (18, Line_Height), Clip_Height);
         Row_X  : constant Natural := Saturating_Add (Box_X, Padding);
         Row_Y  : Natural := Saturating_Add (Box_Y, Padding_V);

         procedure Write (Row : String) is
            Room_W : constant Natural := Clipped_Size (Row_X, Text_W, Clip_Width);
            Room_H : constant Natural := Clipped_Size (Row_Y, Line_Height, Clip_Height);
         begin
            if Room_W > 0 and then Room_H > 0 and then Row /= "" then
               Text.Append
                 (Text_Command'
                    (X      => Row_X,
                     Y      => Row_Y,
                     Width  => Room_W,
                     Height => Room_H,
                     Text   => To_Unbounded_String (Row),
                     Color  => Text_Color,
                     others => <>));
            end if;
            Row_Y := Saturating_Add (Row_Y, Line_Height);
         end Write;
      begin
         Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, Box_X, Box_Y, Box_W, Box_H, Pane_Color);
         Add_Border (Rectangles, Clip_Width, Clip_Height, Box_X, Box_Y, Box_W, Box_H, Border_Color);
         For_Rows (Write'Access);
      end;
   end Draw_Hover_Tooltip;

   procedure Draw_Tooltip_Box
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Text        : in out Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Box_X       : Natural;
      Box_Y       : Natural;
      Box_Width   : Natural;
      Box_Height  : Natural)
   is
      Box_W  : constant Natural := Clipped_Size (Box_X, Box_Width, Clip_Width);
      Box_H  : constant Natural := Clipped_Size (Box_Y, Box_Height, Clip_Height);
   begin
      --  Rectangles and text are rendered in separate passes.  Merely adding
      --  the tooltip fill last therefore does not hide labels already queued
      --  beneath it; remove those covered labels before appending the tooltip
      --  label, preserving the expected overlay stacking order.
      if Box_W > 0 and then Box_H > 0 and then not Text.Is_Empty then
         for Index in reverse Text.First_Index .. Text.Last_Index loop
            declare
               Command : constant Text_Command := Text (Index);
            begin
               if Command.X < Saturating_Add (Box_X, Box_W)
                 and then Box_X < Saturating_Add (Command.X, Command.Width)
                 and then Command.Y < Saturating_Add (Box_Y, Box_H)
                 and then Box_Y < Saturating_Add (Command.Y, Command.Height)
               then
                  Text.Delete (Index);
               end if;
            end;
         end loop;
      end if;

      Add_Clipped_Rect
        (Rectangles, Clip_Width, Clip_Height, Box_X, Box_Y, Box_Width, Box_Height, Pane_Color);
      Add_Border
        (Rectangles, Clip_Width, Clip_Height, Box_X, Box_Y, Box_Width, Box_Height, Border_Color);
   end Draw_Tooltip_Box;

   procedure Draw_Tooltip
     (Rectangles      : in out Rectangle_Command_Vectors.Vector;
      Text            : in out Text_Command_Vectors.Vector;
      Clip_Width      : Natural;
      Clip_Height     : Natural;
      Box_X           : Natural;
      Box_Y           : Natural;
      Box_Width       : Natural;
      Box_Height      : Natural;
      Label_X         : Natural;
      Label_Y         : Natural;
      Label_Width     : Natural;
      Label_Height    : Natural;
      Label_Text      : UString;
      Label_Truncated : Boolean)
   is
      Draw_W : constant Natural := Clipped_Size (Label_X, Label_Width, Clip_Width);
      Draw_H : constant Natural := Clipped_Size (Label_Y, Label_Height, Clip_Height);
   begin
      Draw_Tooltip_Box
        (Rectangles, Text, Clip_Width, Clip_Height, Box_X, Box_Y, Box_Width, Box_Height);

      if Draw_W > 0
        and then Draw_H > 0
        and then Ada.Strings.Unbounded.Length (Label_Text) > 0
      then
         Text.Append
           (Text_Command'
              (X            => Label_X,
               Y            => Label_Y,
               Width        => Draw_W,
               Height       => Draw_H,
               Text         => Label_Text,
               Color        => Text_Color,
               Truncated    => Label_Truncated,
               others       => <>));
      end if;
   end Draw_Tooltip;

   procedure Draw_Caret
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Height      : Natural;
      Line_Height : Positive) is
   begin
      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y,
         Guikit.Layout.Caret_Width (Line_Height), Height, Text_Color);
   end Draw_Caret;

   procedure Draw_Text_Selection
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural) is
   begin
      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Selection_Color);
   end Draw_Text_Selection;

   procedure Draw_Marquee
     (Rectangles  : in out Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural) is
   begin
      Add_Clipped_Rect (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Marquee_Color);
      Add_Border (Rectangles, Clip_Width, Clip_Height, X, Y, Width, Height, Selection_Color);
   end Draw_Marquee;

   procedure Cut_Below
     (Rectangles      : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands   : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Icons           : in out Guikit.Draw.Icon_Command_Vectors.Vector;
      First_Rectangle : Positive;
      First_Text      : Positive;
      First_Icon      : Positive;
      Bottom          : Natural) is
   begin
      for Index in reverse First_Rectangle .. Rectangles.Last_Index loop
         if Rectangles (Index).Y >= Bottom then
            Rectangles.Delete (Index);
         elsif Rectangles (Index).Y + Rectangles (Index).Height > Bottom then
            Rectangles (Index).Height := Bottom - Rectangles (Index).Y;
         end if;
      end loop;
      for Index in reverse First_Text .. Text_Commands.Last_Index loop
         if Text_Commands (Index).Y >= Bottom then
            Text_Commands.Delete (Index);
         else
            Text_Commands (Index).Clip_Bottom := Bottom;
         end if;
      end loop;
      for Index in reverse First_Icon .. Icons.Last_Index loop
         if Icons (Index).Y >= Bottom then
            Icons.Delete (Index);
         else
            Icons (Index).Clip_Bottom := Bottom;
         end if;
      end loop;
   end Cut_Below;

end Guikit.Widgets;
