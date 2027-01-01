with Ada.Wide_Wide_Characters.Handling;

with Guikit.Text_Fields;
with Guikit.Utf8;
with Guikit.Widgets;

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

   --  A line's number as it is drawn.
   function Number_Image (Number : Natural) return String is
      Image : constant String := Natural'Image (Number);
   begin
      return Image (Image'First + 1 .. Image'Last);
   end Number_Image;

   function Numbers_Width
     (Line_Count  : Natural;
      Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Natural
   is
      Wanted : constant Natural :=
        (Number_Image (Line_Count)'Length + 1) * Guikit.Layout.Caret_Advance_Width (Line_Height);
   begin
      return (if Line_Count = 0 or else Wanted > Width / 3 then 0 else Wanted);
   end Numbers_Width;

   --  The lines' rows in a box Width wide, worked out unless Kept has them.
   procedure Wrap_Into
     (Kept        : in out Wrapping;
      Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Line_Height : Positive)
   is
      Columns : constant Positive :=
        Natural'Max (1, Text_Width (Width, Line_Height) / Guikit.Layout.Caret_Advance_Width (Line_Height));
   begin
      if Kept.Columns = Columns and then Kept.Line_Count = Line_Count then
         return;
      end if;
      Kept.Columns := Columns;
      Kept.Line_Count := Line_Count;
      Kept.Rows.Clear;
      for Number in 1 .. Line_Count loop
         declare
            Content : constant String := Line (Number);
            Before  : constant Integer := Content'First - 1;
            From    : Positive := Content'First;
         begin
            if Content'Length = 0 then
               Kept.Rows.Append (Row_Place'(Line => Number, First => 1, Last => 0));
            end if;
            while From <= Content'Last loop
               declare
                  Fits : constant Natural :=
                    Guikit.Utf8.Prefix_By_Units (Content (From .. Content'Last), Columns)'Length;
                  --  A character wider than the box is a row of its own.
                  Take : Natural :=
                    (if Fits > 0 then Fits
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
                  Kept.Rows.Append
                    (Row_Place'(Line => Number, First => From - Before, Last => From + Take - 1 - Before));
                  From := From + Take;
               end;
            end loop;
         end;
      end loop;
   end Wrap_Into;

   --  The Index-th row with its text.
   function Row_At
     (Kept  : Wrapping;
      Line  : not null access function (Index : Positive) return String;
      Index : Positive) return Row
   is
      Place   : constant Row_Place := Kept.Rows (Index);
      Content : constant String := Line (Place.Line);
   begin
      return
        (Text  => To_Unbounded_String (Content (Content'First + Place.First - 1 .. Content'First + Place.Last - 1)),
         Line  => Place.Line,
         First => Place.First);
   end Row_At;

   function Wrap
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height)
      return Row_Vectors.Vector
   is
      Places : Wrapping;
   begin
      Wrap_Into (Places, Line_Count, Line, Width, Line_Height);
      return Rows : Row_Vectors.Vector do
         for Index in 1 .. Natural (Places.Rows.Length) loop
            Rows.Append (Row_At (Places, Line, Index));
         end loop;
      end return;
   end Wrap;

   function Row_Count
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Natural
   is
      Own  : aliased Wrapping;
      Used : constant not null Wrapping_Access := (if Kept = null then Own'Unchecked_Access else Kept);
   begin
      Wrap_Into (Used.all, Line_Count, Line, Width, Line_Height);
      return Natural (Used.Rows.Length);
   end Row_Count;

   function Row_Of
     (Line_Count  : Natural;
      Line        : not null access function (Index : Positive) return String;
      Width       : Natural;
      Found       : Match;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Natural
   is
      Own    : aliased Wrapping;
      Used   : constant not null Wrapping_Access := (if Kept = null then Own'Unchecked_Access else Kept);
      Result : Natural := 0;
   begin
      Wrap_Into (Used.all, Line_Count, Line, Width, Line_Height);
      for Index in 1 .. Natural (Used.Rows.Length) loop
         exit when Used.Rows (Index).Line > Found.Line;
         if Used.Rows (Index).Line = Found.Line and then Used.Rows (Index).First <= Found.First then
            Result := Index;
         end if;
      end loop;
      return Result;
   end Row_Of;

   function Find
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Query      : String)
      return Match_Vectors.Vector
   is
      --  KMP prefix lengths and a ring of byte offsets keep working storage
      --  proportional to the query even for a file with no line breaks.
      package Numbers is new Ada.Containers.Vectors (Positive, Natural);
      Pattern, Prefix, Starts : Numbers.Vector;
      Result : Match_Vectors.Vector;

      function Lower (Code : Natural) return Natural is
        (if Code < 128
         then (if Code in Character'Pos ('A') .. Character'Pos ('Z') then Code + 32 else Code)
         else Wide_Wide_Character'Pos
           (Ada.Wide_Wide_Characters.Handling.To_Lower (Wide_Wide_Character'Val (Code))));

      --  Extend a matched prefix, falling back to its longest matching suffix.
      function Advance (Matched, Code : Natural) return Natural is
         N : Natural := Matched;
      begin
         while N > 0 and then Pattern (N + 1) /= Code loop
            N := Prefix (N);
         end loop;
         return (if Pattern (N + 1) = Code then N + 1 else N);
      end Advance;

      procedure Search_Line (Number : Positive; Content : String) is
         Index : Integer := Content'First;
         Code, Matched : Natural := 0;
         Slot : Positive := 1;
      begin
         while Index <= Content'Last loop
            Starts.Replace_Element (Slot, Index - Content'First + 1);
            Slot := (if Slot = Pattern.Last_Index then 1 else Slot + 1);
            Guikit.Utf8.Decode_Next_Codepoint (Content, Index, Code);
            Matched := Advance (Matched, Lower (Code));
            if Matched = Pattern.Last_Index then
               Result.Append (Match'(Number, Starts (Slot), Index - Content'First));
               Matched := 0;  --  matches do not overlap
            end if;
         end loop;
      end Search_Line;

      Index : Integer := Query'First;
      Code : Natural;
   begin
      while Index <= Query'Last loop
         Guikit.Utf8.Decode_Next_Codepoint (Query, Index, Code);
         Code := Lower (Code);
         Pattern.Append (Code);
         Prefix.Append (Natural'(if Prefix.Is_Empty then 0 else Advance (Prefix.Last_Element, Code)));
         Starts.Append (0);
      end loop;
      if not Pattern.Is_Empty then
         for Number in 1 .. Line_Count loop
            Search_Line (Number, Line (Number));
         end loop;
      end if;
      return Result;
   end Find;

   function Find
     (Line_Count : Natural;
      Line       : not null access function (Index : Positive) return String;
      Next       : not null access procedure
                     (Content : String; From : Positive; First : out Positive; Last : out Natural))
      return Match_Vectors.Vector
   is
      Result : Match_Vectors.Vector;

      procedure Search_Line (Number : Positive; Content : String) is
         From  : Positive := 1;
         First : Positive;
         Last  : Natural;
      begin
         while From <= Content'Length loop
            Next (Content, From, First, Last);
            exit when Last < First or else First < From or else Last > Content'Length;
            Result.Append (Match'(Number, First, Last));
            From := Last + 1;
         end loop;
      end Search_Line;
   begin
      for Number in 1 .. Line_Count loop
         Search_Line (Number, Line (Number));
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
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Kept        : Wrapping_Access := null)
      return Place
   is
      use type Guikit.Code_Highlight.Language;
      Own    : aliased Wrapping;
      Used   : constant not null Wrapping_Access := (if Kept = null then Own'Unchecked_Access else Kept);
      Count  : constant Natural := Row_Count (Line_Count, Line, Width, Line_Height, Used);
      Shown  : constant Natural := Rows_Shown (Height, Line_Height);
      First  : constant Natural := Natural'Min (Scroll, Max_Scroll (Count, Has_Note, Height, Line_Height));
      Below  : constant Natural :=
        Natural'Min (Natural'Max (0, Y) / Line_Height, Natural'Max (1, Shown) - 1);
      Cell_W : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
   begin
      if Count = 0 then
         return (others => <>);
      elsif First + Below >= Count then
         return (Line => Used.Rows.Last_Element.Line, Byte => Used.Rows.Last_Element.Last + 1);
      end if;
      declare
         Item    : constant Row := Row_At (Used.all, Line, First + Below + 1);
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
      Selected    : Selection := No_Selection;
      Numbers     : Natural := 0;
      First_Number : Positive := 1;
      Kept        : Wrapping_Access := null)
   is
      package CH renames Guikit.Code_Highlight;
      use type CH.Language;
      use type CH.Token_Kind;

      Shown    : constant Natural := Rows_Shown (Height, Line_Height);
      Own      : aliased Wrapping;
      Used     : constant not null Wrapping_Access := (if Kept = null then Own'Unchecked_Access else Kept);
      Count    : constant Natural := Row_Count (Line_Count, Line, Width, Line_Height, Used);
      Total    : constant Natural := Count + (if Note'Length > 0 then 1 else 0);
      Furthest : constant Natural := Max_Scroll (Count, Note'Length > 0, Height, Line_Height);
      First    : constant Natural := Natural'Min (Scroll, Furthest);
      Bar_W    : constant Natural := Guikit.Layout.Scaled (4, Line_Height);
      Text_W   : constant Natural := Text_Width (Width, Line_Height);
      Cell_W   : constant Positive := Guikit.Layout.Caret_Advance_Width (Line_Height);
      Lang     : constant CH.Language := Language_Of (File_Name, Line_Count, Line);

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
         while Natural (Used.States.Length) < Item.Line - 1 loop
            Before := (if Used.States.Is_Empty then CH.Normal else Used.States.Last_Element);
            CH.Classify_Line (Lang, Line (Natural (Used.States.Length) + 1), Before, Skip'Access);
            Used.States.Append (Before);
         end loop;
         --  A line's later rows start from what was open at its start.
         Before := (if Item.Line = 1 then CH.Normal else Used.States (Item.Line - 1));
         CH.Classify_Line (Lang, Content, Before, Visit'Access);
      end Draw_Row;

      --  A line's number beside its first row, ending a cell short of it.
      procedure Draw_Number (Item : Row; Row_Y : Natural) is
         Image    : constant String := Number_Image (First_Number - 1 + Item.Line);
         Number_W : constant Natural := Image'Length * Cell_W;
      begin
         if Item.First = 1 and then Number_W + Cell_W <= Natural'Min (Numbers, X) then
            Emit (X - Cell_W - Number_W, Row_Y, Number_W, Image, Guikit.Draw.Syntax_Comment_Color);
         end if;
      end Draw_Number;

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
               From : constant Natural := Edge (Natural'Max (Matches (Index).First, Item.First) - Item.First);
               To   : constant Natural := Edge (Natural'Min (Matches (Index).Last, Row_Last) - Item.First + 1);
               Left : constant Natural := X + Natural'Min (From, To);
               Wide : constant Natural := Natural'Max (From, To) - Natural'Min (From, To);
            begin
               Guikit.Widgets.Draw_Match
                 (Rectangles, Clip_Width, Clip_Height, Left, Row_Y, Wide,
                  Current     => Index = Current,
                  Line_Height => Line_Height);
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
            if First + Index > Count then
               Emit (X, Row_Y, Text_W, Note, Guikit.Draw.Syntax_Comment_Color, Italic => True);
            else
               declare
                  Item : constant Row := Row_At (Used.all, Line, First + Index);
               begin
                  Mark_Selected
                    (Item, Row_Y,
                     Ends_Line => First + Index = Count or else Used.Rows (First + Index + 1).Line /= Item.Line);
                  Mark_Row (Item, Row_Y);
                  Draw_Number (Item, Row_Y);
                  if Lang = CH.Plain_Text then
                     Emit (X, Row_Y, Text_W, To_String (Item.Text), Guikit.Draw.Syntax_Text_Color);
                  else
                     Draw_Row (Item, Row_Y);
                  end if;
               end;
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
