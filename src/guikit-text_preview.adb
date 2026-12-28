with Ada.Wide_Wide_Characters.Handling;

with Guikit.Code_Highlight;
with Guikit.Text_Fields;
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

   function Find
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Query      : String)
      return Match_Vectors.Vector
   is
      --  A character without its case, and the bytes it takes.
      type Folded is record
         Code  : Natural := 0;
         First : Positive := 1;
         Last  : Natural := 0;
      end record;
      type Folded_Text is array (Positive range <>) of Folded;

      function Lower (Code : Natural) return Natural is
        (if Code < 128
         then (if Code in Character'Pos ('A') .. Character'Pos ('Z') then Code + 32 else Code)
         else Wide_Wide_Character'Pos
           (Ada.Wide_Wide_Characters.Handling.To_Lower (Wide_Wide_Character'Val (Code))));

      function Fold (Content : String) return Folded_Text is
         Result : Folded_Text (1 .. Content'Length);
         Count  : Natural := 0;
         Index  : Integer := Content'First;
      begin
         while Index <= Content'Last loop
            declare
               Start : constant Positive := Index;
               Code  : Natural;
            begin
               Guikit.Utf8.Decode_Next_Codepoint (Content, Index, Code);
               Count := Count + 1;
               Result (Count) :=
                 (Code  => Lower (Code),
                  First => Start - Content'First + 1,
                  Last  => Index - Content'First);
            end;
         end loop;
         return Result (1 .. Count);
      end Fold;

      Wanted : constant Folded_Text := Fold (Query);
      Result : Match_Vectors.Vector;
   begin
      if Wanted'Length = 0 then
         return Result;
      end if;
      for Number in 1 .. Line_Count loop
         declare
            Content : constant Folded_Text := Fold (Line (Number));
            At_Char : Positive := 1;
         begin
            while At_Char + Wanted'Length - 1 <= Content'Last loop
               if (for all K in Wanted'Range => Content (At_Char + K - 1).Code = Wanted (K).Code) then
                  Result.Append
                    (Match'(Line  => Number,
                            First => Content (At_Char).First,
                            Last  => Content (At_Char + Wanted'Length - 1).Last));
                  At_Char := At_Char + Wanted'Length;
               else
                  At_Char := At_Char + 1;
               end if;
            end loop;
         end;
      end loop;
      return Result;
   end Find;

   function Row_Of (Rows : Row_Vectors.Vector; Found : Match) return Natural is
      Result : Natural := 0;
   begin
      for Index in 1 .. Natural (Rows.Length) loop
         exit when Rows (Index).Line > Found.Line;
         if Rows (Index).Line = Found.Line and then Rows (Index).First <= Found.First then
            Result := Index;
         end if;
      end loop;
      return Result;
   end Row_Of;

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

   --  Pixels from a row's left edge to the caret after Bytes of it: as a
   --  plain row is laid out, right-to-left text included; a source row's
   --  pieces stand at their cells.
   function Edge
     (Content     : String;
      Bytes       : Natural;
      Plain       : Boolean;
      Text_W      : Natural;
      Line_Height : Positive) return Natural is
     (if Plain
      then Guikit.Text_Fields.Caret_X (Content, Bytes, Text_W, Line_Height, Caret_Width => 0)
      else Guikit.Utf8.Display_Units (Content (Content'First .. Content'First + Bytes - 1))
           * Guikit.Layout.Caret_Advance_Width (Line_Height));

   function Language_Of
     (File_Name  : String;
      Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String)
      return Guikit.Code_Highlight.Language is
     (Guikit.Code_Highlight.Language_Of (File_Name, (if Line_Count = 0 then "" else Line (1))));

   function Place_At
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      File_Name   : String;
      X           : Integer;
      Y           : Integer;
      Width       : Natural;
      Height      : Natural;
      Scroll      : Natural;
      Has_Note    : Boolean;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Place
   is
      use type Guikit.Code_Highlight.Language;
      Rows   : constant Row_Vectors.Vector := Wrap (Line_Count, Line, Width, Line_Height);
      Count  : constant Natural := Natural (Rows.Length);
      Shown  : constant Natural := Rows_Shown (Height, Line_Height);
      First  : constant Natural := Natural'Min (Scroll, Max_Scroll (Count, Has_Note, Height, Line_Height));
      Below  : constant Natural :=
        Natural'Min (Natural'Max (0, Y) / Line_Height, Natural'Max (1, Shown) - 1);
      Cell_W : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
   begin
      if Count = 0 then
         return (others => <>);
      elsif First + Below >= Count then
         return (Line => Rows.Last_Element.Line,
                 Byte => Rows.Last_Element.First + Length (Rows.Last_Element.Text));
      end if;
      declare
         Item    : Row renames Rows (First + Below + 1);
         Content : constant String := To_String (Item.Text);
         Right   : constant Natural := Natural'Min (Natural'Max (0, X), Width);
      begin
         return
           (Line => Item.Line,
            Byte => Item.First
              + (if Language_Of (File_Name, Line_Count, Line) = Guikit.Code_Highlight.Plain_Text
                 then Guikit.Text_Fields.Cursor_At
                        (Content, 0, Right, Text_Width (Width, Line_Height), Line_Height)
                 else Guikit.Utf8.Prefix_By_Units (Content, (Right + Cell_W / 2) / Cell_W)'Length));
      end;
   end Place_At;

   function Word_At (Content : String; Byte : Positive) return Selection is
      type Character_Class is (Letter, Space, Other);

      function Class_Of (Item : Character) return Character_Class is
        (case Item is
            when 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | Character'Val (128) .. Character'Val (255) => Letter,
            when ' ' | ASCII.HT => Space,
            when others => Other);

      function Element (Index : Positive) return Character is (Content (Content'First + Index - 1));

      At_Byte : Positive := Positive'Min (Byte, Natural'Max (1, Content'Length));
      From    : Positive;
      To      : Positive;
   begin
      if Content'Length = 0 then
         return No_Selection;
      end if;
      if Class_Of (Element (At_Byte)) /= Letter and then Byte > 1 and then Byte <= Content'Length
        and then Class_Of (Element (Byte - 1)) = Letter
      then
         At_Byte := Byte - 1;
      end if;
      From := At_Byte;
      To := At_Byte + 1;
      if Class_Of (Element (At_Byte)) /= Other then
         while From > 1 and then Class_Of (Element (From - 1)) = Class_Of (Element (At_Byte)) loop
            From := From - 1;
         end loop;
         while To <= Content'Length and then Class_Of (Element (To)) = Class_Of (Element (At_Byte)) loop
            To := To + 1;
         end loop;
      end if;
      return (From => (1, From), To => (1, To));
   end Word_At;

   function Selected_Text
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Selected   : Selection;
      Line_Break : String := [1 => ASCII.LF])
      return String
   is
      Result : Unbounded_String;
   begin
      for Number in Selected.From.Line .. Natural'Min (Selected.To.Line, Line_Count) loop
         declare
            Content : constant String := Line (Number);
            From    : constant Positive := (if Number = Selected.From.Line then Selected.From.Byte else 1);
            To      : constant Natural :=
              (if Number = Selected.To.Line then Natural'Min (Selected.To.Byte - 1, Content'Length)
               else Content'Length);
         begin
            if Number > Selected.From.Line then
               Append (Result, Line_Break);
            end if;
            if From <= To then
               Append (Result, Content (Content'First + From - 1 .. Content'First + To - 1));
            end if;
         end;
      end loop;
      return To_String (Result);
   end Selected_Text;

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
      Show_Mark   : Boolean := True;
      Matches     : Match_Vectors.Vector := Match_Vectors.Empty_Vector;
      Current     : Natural := 0;
      Selected    : Selection := No_Selection)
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
      Lang     : constant CH.Language := Language_Of (File_Name, Line_Count, Line);
      --  What the lines above the one being drawn left open.
      State      : CH.Line_State := CH.Normal;
      Classified : Natural := 0;

      function Color_Of (Kind : CH.Token_Kind) return Guikit.Draw.Render_Color is
        (case Kind is
            when CH.Plain        => Guikit.Draw.Syntax_Text_Color,
            when CH.Keyword      => Guikit.Draw.Syntax_Keyword_Color,
            when CH.Comment      => Guikit.Draw.Syntax_Comment_Color,
            when CH.Text_Literal => Guikit.Draw.Syntax_Literal_Color,
            when CH.Number       => Guikit.Draw.Syntax_Number_Color,
            when CH.Tag          => Guikit.Draw.Syntax_Tag_Color,
            when CH.Failure      => Guikit.Draw.Syntax_Failure_Color,
            when CH.Caution      => Guikit.Draw.Syntax_Caution_Color);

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

      --  The first match not above the row being drawn.
      Next_Match : Positive := 1;

      procedure Fill (At_X, At_Y, W, H : Natural; Color : Guikit.Draw.Render_Color) is
      begin
         if At_X < Clip_Width and then At_Y < Clip_Height and then W > 0 and then H > 0 then
            Rectangles.Append
              (Guikit.Draw.Rectangle_Command'
                 (X      => At_X,
                  Y      => At_Y,
                  Width  => Natural'Min (W, Clip_Width - At_X),
                  Height => Natural'Min (H, Clip_Height - At_Y),
                  Color  => Color));
         end if;
      end Fill;

      --  The matches' parts in a row, behind its text.
      procedure Mark_Row (Item : Row; Row_Y : Natural) is
         Content  : constant String := To_String (Item.Text);
         Row_Last : constant Natural := Item.First + Content'Length - 1;

         function Edge (Bytes : Natural) return Natural is
           (Edge (Content, Bytes, Lang = CH.Plain_Text, Text_W, Line_Height));
      begin
         while Next_Match <= Natural (Matches.Length)
           and then (Matches (Next_Match).Line < Item.Line
                     or else (Matches (Next_Match).Line = Item.Line and then Matches (Next_Match).Last < Item.First))
         loop
            Next_Match := Next_Match + 1;
         end loop;
         for Index in Next_Match .. Natural (Matches.Length) loop
            exit when Matches (Index).Line > Item.Line or else Matches (Index).First > Row_Last;
            declare
               From  : constant Natural := Edge (Natural'Max (Matches (Index).First, Item.First) - Item.First);
               To    : constant Natural := Edge (Natural'Min (Matches (Index).Last, Row_Last) - Item.First + 1);
               Left  : constant Natural := X + Natural'Min (From, To);
               Wide  : constant Natural := Natural'Max (From, To) - Natural'Min (From, To);
               Thick : constant Positive := Guikit.Layout.Scaled (1, Line_Height);
            begin
               Fill (Left, Row_Y, Wide, Line_Height, Guikit.Draw.Syntax_Match_Color);
               if Index = Current then
                  Fill (Left, Row_Y, Wide, Thick, Guikit.Draw.Accent_Orange_Color);
                  Fill (Left, Row_Y + Line_Height - Thick, Wide, Thick, Guikit.Draw.Accent_Orange_Color);
                  Fill (Left, Row_Y, Thick, Line_Height, Guikit.Draw.Accent_Orange_Color);
                  Fill (Left + Wide - Natural'Min (Wide, Thick), Row_Y, Thick, Line_Height,
                        Guikit.Draw.Accent_Orange_Color);
               end if;
            end;
         end loop;
      end Mark_Row;

      --  The selection's part in a row; past the end of a line it goes on
      --  from, half a cell for the line's end, so an empty line shows it.
      procedure Mark_Selected (Item : Row; Row_Y : Natural; Ends_Line : Boolean) is
         Content : constant String := To_String (Item.Text);
         Past    : constant Boolean := Ends_Line and then Selected.To.Line > Item.Line;
         From    : constant Natural :=
           (if Selected.From.Line < Item.Line then 0
            else Natural'Min (Content'Length, Natural'Max (0, Selected.From.Byte - Item.First)));
         To      : constant Natural :=
           (if Selected.To.Line > Item.Line then Content'Length
            else Natural'Min (Content'Length, Natural'Max (0, Selected.To.Byte - Item.First)));
      begin
         if Item.Line not in Selected.From.Line .. Selected.To.Line
           or else not (Selected.From < Selected.To)
         then
            return;
         end if;
         if From < To then
            declare
               One   : constant Natural := Edge (Content, From, Lang = CH.Plain_Text, Text_W, Line_Height);
               Other : constant Natural := Edge (Content, To, Lang = CH.Plain_Text, Text_W, Line_Height);
            begin
               Fill (X + Natural'Min (One, Other), Row_Y, Natural'Max (One, Other) - Natural'Min (One, Other),
                     Line_Height, Guikit.Draw.Syntax_Selection_Color);
            end;
         end if;
         if Past then
            Fill (X + Edge (Content, Content'Length, Lang = CH.Plain_Text, Text_W, Line_Height), Row_Y,
                  Natural'Max (1, Cell_W / 2), Line_Height, Guikit.Draw.Syntax_Selection_Color);
         end if;
      end Mark_Selected;
   begin
      for Index in 1 .. Natural'Min (Shown, Total - First) loop
         declare
            Row_Y : constant Natural := Y + (Index - 1) * Line_Height;
         begin
            if First + Index <= Count then
               Mark_Selected
                 (Wrapped.Element (First + Index), Row_Y,
                  Ends_Line => First + Index = Count
                               or else Wrapped (First + Index + 1).Line /= Wrapped (First + Index).Line);
               Mark_Row (Wrapped.Element (First + Index), Row_Y);
            end if;
            if First + Index > Count then
               Emit (X, Row_Y, Text_W, Note, Guikit.Draw.Syntax_Comment_Color, Italic => True);
            elsif Lang = CH.Plain_Text then
               Emit (X, Row_Y, Text_W, To_String (Wrapped.Element (First + Index).Text), Guikit.Draw.Syntax_Text_Color);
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
