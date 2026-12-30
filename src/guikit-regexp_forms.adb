with Ada.Real_Time;

with Guikit.Layout;
with Regexp;

with Hostkit;

package body Guikit.Regexp_Forms is

   use Ada.Strings.Unbounded;
   use type Regexp.Compile_Status;

   --  How many names are shown below the blocks.
   Shown_Names : constant := 4;

   --  How long names are tried: some expressions take long over a name, and
   --  this is done again with every letter typed.
   Trying_Time : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (40);

   --  The controls' keys. A block's have its number behind them.
   Where_Key      : constant String := "where";
   Kind_Key       : constant String := "kind";
   Text_Key       : constant String := "text";
   Form_Key       : constant String := "form";
   Times_Key      : constant String := "times";
   Up_Key         : constant String := "up";
   Down_Key       : constant String := "down";
   Drop_Key       : constant String := "drop";
   Add_Key        : constant String := "add";
   Expression_Key : constant String := "expression";
   Sample_Key     : constant String := "sample";
   Cancel_Key     : constant String := "cancel";
   Apply_Key      : constant String := "apply";

   --  The labels of a block's buttons: arrows and a cross, in UTF-8.
   Up_Arrow   : constant String := Character'Val (16#E2#) & Character'Val (16#86#) & Character'Val (16#91#);
   Down_Arrow : constant String := Character'Val (16#E2#) & Character'Val (16#86#) & Character'Val (16#93#);
   Cross      : constant String := Character'Val (16#C3#) & Character'Val (16#97#);

   function Said (Key : String) return Unbounded_String is
     (To_Unbounded_String (Text (Key)));

   function Number (Value : Natural) return String is
      Image : constant String := Value'Image;
   begin
      return Image (Image'First + 1 .. Image'Last);
   end Number;

   function Of_Block (Key : String; Index : Positive) return Unbounded_String is
     (To_Unbounded_String (Key & Number (Index)));

   function Kind_Label (Item : Block_Kind) return String is
     (case Item is
         when Literal   => "regexp.kind.literal",
         when Digit     => "regexp.kind.digit",
         when Letter    => "regexp.kind.letter",
         when Separator => "regexp.kind.separator",
         when Date      => "regexp.kind.date",
         when One_Of    => "regexp.kind.one_of",
         when Anything  => "regexp.kind.anything");

   function Times_Label (Item : Repeat) return String is
     (case Item is
         when Once        => "regexp.times.once",
         when Maybe       => "regexp.times.maybe",
         when Several     => "regexp.times.several",
         when Any_Number  => "regexp.times.any",
         when Twice       => "regexp.times.two",
         when Three_Times => "regexp.times.three",
         when Four_Times  => "regexp.times.four");

   function Where_Label (Item : Extent) return String is
     (case Item is
         when Anywhere  => "regexp.where.anywhere",
         when Whole     => "regexp.where.whole",
         when Beginning => "regexp.where.beginning",
         when Ending    => "regexp.where.ending");

   --  A date as it is written.
   function Date_Label (Item : Date_Form) return String is
     (case Item is
         when Year_First  => "2026-12-31",
         when Day_First   => "31.12.2026",
         when Digits_Only => "20261231");

   function Plain (Text : Unbounded_String; Columns : Natural := 0; Look : RF.Tone := RF.Plain) return RF.Cell is
     ((Value => Text, Columns => Columns, Look => Look, others => <>));

   function Pressing (Key, Label : Unbounded_String; Name : String := ""; Enabled : Boolean := True) return RF.Cell is
     ((Key     => Key,
       Kind    => RF.Button,
       Value   => Label,
       Name    => (if Name = "" then Label else Said (Name)),
       Enabled => Enabled,
       others  => <>));

   function Draft_For (Text : String; Is_Expression : Boolean) return Draft is
      Start : Pattern;
   begin
      Start.Blocks.Append (Block'(Text => To_Unbounded_String (Text), others => <>));
      return
        (if Is_Expression and then Text /= "" then With_Expression ((others => <>), Text)
         else With_Blocks ((others => <>), Start));
   end Draft_For;

   function First_Field (Item : Draft) return String is
     (if Item.As_Blocks then Text_Key & "1" else Expression_Key);

   --  How much of a line is shown before what matches in it, and in all.
   Shown_Before : constant := 24;
   Shown_Bytes  : constant := 300;

   --  A name or a line as it is shown: a long one from a little before First,
   --  which moves along with Last.
   function Excerpt (Text : String; First : in out Natural; Last : in out Natural) return Unbounded_String is
      Ellipsis : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);
      From     : Natural := (if First > 2 * Shown_Before then First - Shown_Before else 1);

      function At_Start (Offset : Positive) return Boolean is
        (Offset > Text'Length or else Character'Pos (Text (Text'First + Offset - 1)) not in 16#80# .. 16#BF#);
      To : Natural;
   begin
      while not At_Start (From) loop
         From := From + 1;
      end loop;
      To := Natural'Min (Text'Length, From + Shown_Bytes);
      while not At_Start (To + 1) loop
         To := To + 1;
      end loop;
      if From > 1 then
         First := First - From + 1 + Ellipsis'Length;
         Last := Last - From + 1 + Ellipsis'Length;
      end if;
      Last := Natural'Min (Last, To - From + 1 + (if From > 1 then Ellipsis'Length else 0));
      return To_Unbounded_String
        ((if From > 1 then Ellipsis else "") & Text (Text'First + From - 1 .. Text'First + To - 1));
   end Excerpt;

   --  Row for block Index of Item.
   function Block_Row (Item : Pattern; Index : Positive) return RF.Row is
      Part  : constant Block := Item.Blocks (Index);
      Kinds : RF.Cell :=
        (Key => Of_Block (Kind_Key, Index), Name => Said ("regexp.block"), Kind => RF.Choice,
         Chosen => Block_Kind'Pos (Part.Kind) + 1, others => <>);
      Times : RF.Cell :=
        (Key => Of_Block (Times_Key, Index), Name => Said ("regexp.times"), Kind => RF.Choice,
         Chosen => Repeat'Pos (Part.Times) + 1, others => <>);
   begin
      for Kind in Block_Kind loop
         Kinds.Options.Append (Said (Kind_Label (Kind)));
      end loop;
      for Count in Repeat loop
         Times.Options.Append (Said (Times_Label (Count)));
      end loop;
      return Result : RF.Row do
         Result.Cells.Append (Plain (To_Unbounded_String (Number (Index)), Columns => 2, Look => RF.Muted));
         Result.Cells.Append (Kinds);
         case Part.Kind is
            when Literal | One_Of =>
               Result.Cells.Append
                 (RF.Cell'
                    (Key => Of_Block (Text_Key, Index), Kind => RF.Entry_Field, Value => Part.Text,
                     Name => Said (Kind_Label (Part.Kind)), others => <>));
            when Date =>
               declare
                  Forms : RF.Cell :=
                    (Key => Of_Block (Form_Key, Index), Name => Said ("regexp.kind.date"), Kind => RF.Choice,
                     Chosen => Date_Form'Pos (Part.Form) + 1, Fills => True, others => <>);
               begin
                  for Form in Date_Form loop
                     Forms.Options.Append (To_Unbounded_String (Date_Label (Form)));
                  end loop;
                  Result.Cells.Append (Forms);
               end;
            when Digit     => Result.Cells.Append (Plain (Said ("regexp.hint.digit"), Look => RF.Muted));
            when Letter    => Result.Cells.Append (Plain (Said ("regexp.hint.letter"), Look => RF.Muted));
            when Separator => Result.Cells.Append (Plain (Said ("regexp.hint.separator"), Look => RF.Muted));
            when Anything  => Result.Cells.Append (Plain (Said ("regexp.hint.anything"), Look => RF.Muted));
         end case;
         Result.Cells.Append (Times);
         Result.Cells.Append
           (Pressing (Of_Block (Up_Key, Index), To_Unbounded_String (Up_Arrow), "regexp.up", Index > 1));
         Result.Cells.Append
           (Pressing
              (Of_Block (Down_Key, Index), To_Unbounded_String (Down_Arrow), "regexp.down",
               Index < Item.Blocks.Last_Index));
         Result.Cells.Append (Pressing (Of_Block (Drop_Key, Index), To_Unbounded_String (Cross), "regexp.remove"));
      end return;
   end Block_Row;

   --  What is said of the expression, and whether it is wrong.
   function Verdict_Cell (Item : Draft; Built : Compilation) return RF.Cell is
      Verdict : constant Guikit.Regexp_Builder.Verdict := Verdict_Of (To_String (Item.Expression), Built);
      Key     : constant String := To_String (Verdict.Key);
      Words   : constant String :=
        (if Verdict.Position > 0 then Text (Key, "position", Number (Verdict.Position)) else Text (Key));
   begin
      return
        Plain
          (To_Unbounded_String (Words),
           Look =>
             (if Built.Status = Regexp.Compile_Ok then RF.Plain
              elsif Built.Status = Regexp.Empty_Pattern then RF.Muted
              else RF.Failed));
   end Verdict_Cell;

   function Rows_Of (Item : Draft; Tried_On : Samples) return RF.Row_Vectors.Vector is
      Draft : Guikit.Regexp_Builder.Draft renames Item;
      Built : constant Compilation := Compiled (To_String (Draft.Expression));
      Right : constant Boolean := Built.Status = Regexp.Compile_Ok;
      Rows  : RF.Row_Vectors.Vector;

      --  The labels before the fields are as wide as the widest of them.
      Label_Columns : constant Natural :=
        Natural'Max
          (Guikit.Layout.Label_Pixel_Width (Text ("regexp.expression"), 1),
           Guikit.Layout.Label_Pixel_Width (Text ("regexp.sample"), 1));

      procedure Add_Where is
         Item  : RF.Row;
         Where : RF.Cell :=
           (Key => To_Unbounded_String (Where_Key), Name => Said ("regexp.where"), Kind => RF.Choice,
            Chosen => Extent'Pos (Draft.Blocks.Where) + 1, others => <>);
         Label : constant String :=
           Text (if Tried_On.Are_Lines then "regexp.where_in_line" else "regexp.where");
      begin
         for Extent in Guikit.Regexp_Builder.Extent loop
            Where.Options.Append (Said (Where_Label (Extent)));
         end loop;
         Item.Cells.Append
           (Plain (To_Unbounded_String (Label), Columns => Guikit.Layout.Label_Pixel_Width (Label, 1)));
         Item.Cells.Append (Where);
         Rows.Append (Item);
      end Add_Where;

      procedure Add_Foot is
         Typed   : RF.Row := (At_End => True, Line_Above => True, others => <>);
         Said_Of : RF.Row := (At_End => True, others => <>);
         Tried   : RF.Row := (At_End => True, others => <>);
         First   : Natural;
         Last    : Natural;
         Fits    : constant Boolean :=
           Right and then Matches (Built.Expression, To_String (Draft.Sample), First, Last);
      begin
         Typed.Cells.Append (Plain (Said ("regexp.expression"), Columns => Label_Columns));
         Typed.Cells.Append
           (RF.Cell'
              (Key => To_Unbounded_String (Expression_Key), Name => Said ("regexp.expression"),
               Kind => RF.Entry_Field, Value => Draft.Expression, others => <>));
         Rows.Append (Typed);
         Said_Of.Cells.Append (Plain (Null_Unbounded_String, Columns => Label_Columns));
         Said_Of.Cells.Append (Verdict_Cell (Draft, Built));
         Rows.Append (Said_Of);
         Tried.Cells.Append (Plain (Said ("regexp.sample"), Columns => Label_Columns));
         Tried.Cells.Append
           (RF.Cell'
              (Key => To_Unbounded_String (Sample_Key), Name => Said ("regexp.sample"),
               Kind => RF.Entry_Field, Value => Draft.Sample, others => <>));
         --  As wide whatever it says, so the field keeps its width.
         Tried.Cells.Append
           (Plain
              ((if not Right or else Length (Draft.Sample) = 0 then Null_Unbounded_String
                elsif Fits then Said ("regexp.sample.fits")
                else Said ("regexp.sample.fits_not")),
               Columns =>
                 Natural'Max
                   (Guikit.Layout.Label_Pixel_Width (Text ("regexp.sample.fits"), 1),
                    Guikit.Layout.Label_Pixel_Width (Text ("regexp.sample.fits_not"), 1)),
               Look => (if Fits then RF.Plain else RF.Muted)));
         Rows.Append (Tried);
      end Add_Foot;

      --  How many of the names or lines match, and some of them, those that
      --  match first.
      procedure Add_Names is
         Names  : Hostkit.String_Vectors.Vector renames Tried_On.Texts;
         Others_Shown : RF.Row_Vectors.Vector;
         Shown  : RF.Row_Vectors.Vector;
         Count  : Natural := 0;
         First  : Natural;
         Last   : Natural;
         Head   : RF.Row := (At_End => True, Line_Above => True, others => <>);
         Began  : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
         --  The names were not all tried: at least Count match.
         Cut_Short : Boolean := False;
      begin
         for Name of Names loop
            if Right and then Ada.Real_Time.">=" (Ada.Real_Time."-" (Ada.Real_Time.Clock, Began), Trying_Time) then
               Cut_Short := True;
               exit;
            end if;
            declare
               Item : RF.Row := (At_End => True, others => <>);
            begin
               if Right and then Matches (Built.Expression, To_String (Name), First, Last) then
                  Count := Count + 1;
                  if Natural (Shown.Length) < Shown_Names then
                     declare
                        Text : constant Unbounded_String := Excerpt (To_String (Name), First, Last);
                     begin
                        Item.Cells.Append
                          (RF.Cell'
                             (Kind => RF.Sample, Value => Text, Mark_First => First, Mark_Last => Last, others => <>));
                     end;
                     Shown.Append (Item);
                  end if;
               elsif Natural (Others_Shown.Length) < Shown_Names then
                  First := 1;
                  Last := 0;
                  Item.Cells.Append (Plain (Excerpt (To_String (Name), First, Last), Look => RF.Muted));
                  Others_Shown.Append (Item);
               end if;
            end;
         end loop;
         Head.Cells.Append
           (Plain
              (To_Unbounded_String
                 (Text
                    ((if Tried_On.Are_Lines then "regexp.lines" else "regexp.names"),
                     "count", Number (Count) & (if Cut_Short then "+" else ""),
                     "total", Number (Natural (Names.Length))))));
         Rows.Append (Head);
         for Item of Others_Shown loop
            exit when Natural (Shown.Length) >= Shown_Names;
            Shown.Append (Item);
         end loop;
         --  As many rows whatever is tried, so nothing moves.
         while Natural (Shown.Length) < Shown_Names loop
            Shown.Append (RF.Row'(At_End => True, others => <>));
         end loop;
         Rows.Append (Shown);
      end Add_Names;

      procedure Add_Buttons is
         Item : RF.Row := (At_End => True, others => <>);
      begin
         Item.Cells.Append (Pressing (To_Unbounded_String (Cancel_Key), Said ("regexp.cancel")));
         Item.Cells.Append (Pressing (To_Unbounded_String (Apply_Key), Said ("regexp.apply"), Enabled => Right));
         Rows.Append (Item);
      end Add_Buttons;
   begin
      if Draft.As_Blocks then
         Add_Where;
         for Index in 1 .. Draft.Blocks.Blocks.Last_Index loop
            Rows.Append (Block_Row (Draft.Blocks, Index));
         end loop;
         declare
            Item : RF.Row;
         begin
            Item.Cells.Append
              (Pressing
                 (To_Unbounded_String (Add_Key), Said ("regexp.add"),
                  Enabled => Draft.Blocks.Blocks.Last_Index < Max_Blocks));
            Rows.Append (Item);
         end;
      else
         declare
            Item : RF.Row;
         begin
            Item.Cells.Append (Plain (Said ("regexp.no_blocks"), Look => RF.Muted));
            Rows.Append (Item);
         end;
      end if;
      Add_Foot;
      Add_Names;
      Add_Buttons;
      return Rows;
   end Rows_Of;

   function Is_Right (Item : Draft) return Boolean is
     (Compiled (To_String (Item.Expression)).Status = Regexp.Compile_Ok);

   procedure Follow (Item : in out Draft; What : RF.Change; Focus : out Unbounded_String; Answer : out Outcome) is
      Key    : constant String := To_String (What.Key);
      Draft  : Guikit.Regexp_Builder.Draft renames Item;
      Blocks : Pattern := Draft.Blocks;

      --  The block Key is about when it begins with Prefix, 0 for none.
      function Block_For (Prefix : String) return Natural is
         Result : Natural := 0;
      begin
         if Key'Length <= Prefix'Length or else Key (Key'First .. Key'First + Prefix'Length - 1) /= Prefix then
            return 0;
         end if;
         for Digit of Key (Key'First + Prefix'Length .. Key'Last) loop
            if Digit not in '0' .. '9' or else Result > Max_Blocks then
               return 0;
            end if;
            Result := Result * 10 + Character'Pos (Digit) - Character'Pos ('0');
         end loop;
         return (if Result in 1 .. Blocks.Blocks.Last_Index then Result else 0);
      end Block_For;

      --  Have the helper at Blocks, the keyboard at Onto.
      procedure Take_Blocks (Onto : String := "") is
      begin
         Item := With_Blocks (Draft, Blocks);
         Focus := To_Unbounded_String (Onto);
      end Take_Blocks;

      procedure Choose_Option is
         Option : constant Natural := What.Option - 1;
      begin
         if Key = Where_Key then
            Blocks.Where := Extent'Val (Option);
         elsif Block_For (Kind_Key) > 0 then
            Blocks.Blocks (Block_For (Kind_Key)).Kind := Block_Kind'Val (Option);
         elsif Block_For (Times_Key) > 0 then
            Blocks.Blocks (Block_For (Times_Key)).Times := Repeat'Val (Option);
         elsif Block_For (Form_Key) > 0 then
            Blocks.Blocks (Block_For (Form_Key)).Form := Date_Form'Val (Option);
         end if;
         Take_Blocks;
      end Choose_Option;

      procedure Take_Text is
      begin
         if Key = Expression_Key then
            Item := With_Expression (Draft, To_String (What.Text));
         elsif Key = Sample_Key then
            Item.Sample := What.Text;
         elsif Block_For (Text_Key) > 0 then
            Blocks.Blocks (Block_For (Text_Key)).Text := What.Text;
            Item := With_Blocks (Draft, Blocks);
         end if;
      end Take_Text;

      procedure Move_Block (From, To : Positive; Along : String) is
      begin
         Blocks.Blocks.Swap (From, To);
         Take_Blocks (Along & Number (To));
      end Move_Block;
   begin
      Focus := Null_Unbounded_String;
      Answer := Goes_On;
      case What.Kind is
         when RF.Nothing =>
            null;
         when RF.Option_Chosen =>
            Choose_Option;
         when RF.Text_Changed =>
            Take_Text;
         when RF.Pressed =>
            if Key = Cancel_Key then
               Answer := Cancelled;
            elsif Key = Apply_Key then
               Answer := (if Is_Right (Item) then Accepted else Goes_On);
            elsif Key = Add_Key and then Blocks.Blocks.Last_Index < Max_Blocks then
               Blocks.Blocks.Append (Block'(others => <>));
               Take_Blocks (Text_Key & Number (Blocks.Blocks.Last_Index));
            elsif Block_For (Up_Key) > 1 then
               Move_Block (Block_For (Up_Key), Block_For (Up_Key) - 1, Up_Key);
            elsif Block_For (Down_Key) in 1 .. Blocks.Blocks.Last_Index - 1 then
               Move_Block (Block_For (Down_Key), Block_For (Down_Key) + 1, Down_Key);
            elsif Block_For (Drop_Key) > 0 then
               declare
                  Index : constant Positive := Block_For (Drop_Key);
               begin
                  Blocks.Blocks.Delete (Index);
                  Take_Blocks
                    (if Blocks.Blocks.Is_Empty then Add_Key
                     else Drop_Key & Number (Positive'Min (Index, Blocks.Blocks.Last_Index)));
               end;
            end if;
      end case;
   end Follow;

   procedure Draw
     (Form          : in out RF.Form;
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
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector) is
   begin
      RF.Build_Frame
        (F             => Form,
         Title         => Said ("regexp.title"),
         Close_Label   => Said ("palette.close"),
         X             => X,
         Y             => Y,
         Width         => Width,
         Height        => Height,
         Clip_Width    => Clip_Width,
         Clip_Height   => Clip_Height,
         Line_Height   => Line_Height,
         Focused       => Focused,
         Hover_X       => Hover_X,
         Hover_Y       => Hover_Y,
         Rectangles    => Rectangles,
         Text          => Text,
         Accessibility => Accessibility);
   end Draw;

end Guikit.Regexp_Forms;
