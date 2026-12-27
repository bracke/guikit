with Guikit.Code_Highlight;
with Guikit.Utf8;

package body Guikit.Text_Preview is

   use Ada.Strings.Unbounded;
   use type Guikit.Draw.Render_Color;

   function Text_Width
     (Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural
   is
      Kept : constant Natural := 2 * Guikit.Layout.Scaled (4, Line_Height);
   begin
      return (if Width > Kept then Width - Kept else Width);
   end Text_Width;

   function Wrap
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Row_Vectors.Vector
   is
      Columns : constant Positive :=
        Natural'Max (1, Text_Width (Width, Line_Height) / Guikit.Layout.Caret_Advance_Width (Line_Height));
      Rows    : Row_Vectors.Vector;
   begin
      for Number in 1 .. Line_Count loop
         declare
            Content : constant String := Line (Number);
            From    : Positive := Content'First;
         begin
            if Content'Length = 0 then
               Rows.Append (Row'(Text => Null_Unbounded_String, Line => Number, First => 1));
            end if;
            while From <= Content'Last loop
               declare
                  Fits : constant String := Guikit.Utf8.Prefix_By_Units (Content (From .. Content'Last), Columns);
                  --  A character wider than the box is a row of its own.
                  Take : Natural :=
                    (if Fits'Length > 0 then Fits'Length
                     else Natural'Max
                            (1, Guikit.Utf8.Prefix_By_Units (Content (From .. Content'Last), 2)'Length));
               begin
                  --  Short of the line's end, break after the row's last space.
                  if From + Take - 1 < Content'Last then
                     for Index in reverse From + 1 .. From + Take - 1 loop
                        if Content (Index) = ' ' then
                           Take := Index - From + 1;
                           exit;
                        end if;
                     end loop;
                  end if;
                  Rows.Append
                    (Row'(Text  => To_Unbounded_String (Content (From .. From + Take - 1)),
                          Line  => Number,
                          First => From - Content'First + 1));
                  From := From + Take;
               end;
            end loop;
         end;
      end loop;
      return Rows;
   end Wrap;

   function Max_Scroll
     (Row_Count   : Natural;
      Has_Note    : Boolean;
      Height      : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural
   is
      Shown : constant Natural := Rows_Shown (Height, Line_Height);
      Total : constant Natural := Row_Count + (if Has_Note then 1 else 0);
   begin
      return (if Total > Shown then Total - Shown else 0);
   end Max_Scroll;

   procedure Draw
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      File_Name   : String;
      Scroll      : Natural := 0;
      Note        : String := "";
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Show_Mark   : Boolean := True)
   is
      package CH renames Guikit.Code_Highlight;
      use type CH.Language;
      use type CH.Token_Kind;

      Shown    : constant Natural := Rows_Shown (Height, Line_Height);
      Wrapped  : constant Row_Vectors.Vector := Wrap (Line_Count, Line, Width, Line_Height);
      Count    : constant Natural := Natural (Wrapped.Length);
      Total    : constant Natural := Count + (if Note'Length > 0 then 1 else 0);
      Furthest : constant Natural := Max_Scroll (Count, Note'Length > 0, Height, Line_Height);
      First    : constant Natural := Natural'Min (Scroll, Furthest);
      Bar_W    : constant Natural := Guikit.Layout.Scaled (4, Line_Height);
      Text_W   : constant Natural := Text_Width (Width, Line_Height);
      Cell_W   : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Lang     : constant CH.Language := CH.Language_Of (File_Name, (if Line_Count = 0 then "" else Line (1)));
      --  What the lines above the one being drawn left open.
      State      : CH.Line_State := CH.Normal;
      Classified : Natural := 0;

      function Color_Of (Kind : CH.Token_Kind) return Guikit.Draw.Render_Color is
        (case Kind is
            when CH.Plain        => Guikit.Draw.Text_Color,
            when CH.Keyword      => Guikit.Draw.Accent_Blue_Color,
            when CH.Comment      => Guikit.Draw.Muted_Text_Color,
            when CH.Text_Literal => Guikit.Draw.Accent_Green_Color,
            when CH.Number       => Guikit.Draw.Accent_Orange_Color,
            when CH.Tag          => Guikit.Draw.Accent_Purple_Color);

      --  A piece of a row, clipped to what can be drawn.
      procedure Emit
        (At_X, At_Y, Piece_W : Natural;
         Piece               : String;
         Color               : Guikit.Draw.Render_Color;
         Italic              : Boolean := False)
      is
         Draw_W : constant Natural :=
           (if At_X >= Clip_Width then 0 else Natural'Min (Piece_W, Clip_Width - At_X));
         Draw_H : constant Natural :=
           (if At_Y >= Clip_Height then 0 else Natural'Min (Line_Height, Clip_Height - At_Y));
         Fitted : constant String :=
           (if Guikit.Utf8.Display_Units (Piece) * Cell_W <= Draw_W then Piece
            else Guikit.Utf8.Fit_With_Ellipsis (Piece, Draw_W / Cell_W));
      begin
         if Draw_W > 0 and then Draw_H > 0 and then Fitted'Length > 0 then
            Text.Append
              (Guikit.Draw.Text_Command'
                 (X         => At_X,
                  Y         => At_Y,
                  Width     => Draw_W,
                  Height    => Draw_H,
                  Text      => To_Unbounded_String (Fitted),
                  Color     => Color,
                  Truncated => Fitted'Length /= Piece'Length,
                  Italic    => Italic,
                  others    => <>));
         end if;
      end Emit;

      --  One row: the parts of its line's runs that fall in it.
      procedure Draw_Row (Item : Row; Row_Y : Natural) is
         Content  : constant String := Line (Item.Line);
         Origin   : constant Integer := Content'First - 1;
         Row_From : constant Natural := Origin + Item.First;
         Row_Last : constant Natural := Row_From + Length (Item.Text) - 1;
         Before   : CH.Line_State;

         procedure Visit (Run_First, Run_Last : Positive; Kind : CH.Token_Kind) is
            From : constant Natural := Natural'Max (Run_First, Row_From);
            To   : constant Natural := Natural'Min (Run_Last, Row_Last);
         begin
            if From <= To and then (for some C of Content (From .. To) => C /= ' ') then
               Emit
                 (X + Guikit.Utf8.Display_Units (Content (Row_From .. From - 1)) * Cell_W, Row_Y,
                  Guikit.Utf8.Display_Units (Content (From .. To)) * Cell_W,
                  Content (From .. To), Color_Of (Kind), Italic => Kind = CH.Comment);
            end if;
         end Visit;

         procedure Skip (Run_First, Run_Last : Positive; Kind : CH.Token_Kind) is null;
      begin
         --  The lines above, once each, for what they leave open.
         while Classified < Item.Line - 1 loop
            Classified := Classified + 1;
            CH.Classify_Line (Lang, Line (Classified), State, Skip'Access);
         end loop;
         --  A line's later rows start from what was open at its start.
         Before := State;
         CH.Classify_Line (Lang, Content, Before, Visit'Access);
      end Draw_Row;
   begin
      for Index in 1 .. Natural'Min (Shown, Total - First) loop
         declare
            Row_Y : constant Natural := Y + (Index - 1) * Line_Height;
         begin
            if First + Index > Count then
               Emit (X, Row_Y, Text_W, Note, Guikit.Draw.Muted_Text_Color, Italic => True);
            elsif Lang = CH.Plain_Text then
               Emit (X, Row_Y, Text_W, To_String (Wrapped.Element (First + Index).Text), Guikit.Draw.Text_Color);
            else
               Draw_Row (Wrapped.Element (First + Index), Row_Y);
            end if;
         end;
      end loop;

      if Show_Mark and then Furthest > 0 and then Shown > 0 then
         declare
            Track_H : constant Natural := Shown * Line_Height;
            Thumb_H : constant Natural :=
              Natural'Min (Track_H, Natural'Max (Line_Height, Track_H * Shown / Total));
            Thumb_Y : constant Natural := Y + (Track_H - Thumb_H) * First / Furthest;
            Thumb_X : constant Natural := X + Width - Natural'Min (Width, Bar_W);
         begin
            if Thumb_X < Clip_Width and then Thumb_Y < Clip_Height then
               Rectangles.Append
                 (Guikit.Draw.Rectangle_Command'
                    (X      => Thumb_X,
                     Y      => Thumb_Y,
                     Width  => Natural'Min (Bar_W, Clip_Width - Thumb_X),
                     Height => Natural'Min (Thumb_H, Clip_Height - Thumb_Y),
                     Color  => Guikit.Draw.Accent_Gray_Color));
            end if;
         end;
      end if;
   end Draw;

end Guikit.Text_Preview;
