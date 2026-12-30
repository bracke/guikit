with Ada.Strings.Fixed;

package body Guikit.Regexp_Builder is

   use Ada.Strings.Unbounded;

   --  What the kinds without text of their own are written as.
   Digit_Text     : constant String := "\d";
   Letter_Text    : constant String := "\p{L}";
   Separator_Text : constant String := "[ _.-]";
   Any_Text       : constant String := ".";

   function Date_Text (Form : Date_Form) return String is
     (case Form is
         when Year_First  => "\d{4}-\d{2}-\d{2}",
         when Day_First   => "\d{2}\.\d{2}\.\d{4}",
         when Digits_Only => "\d{8}");

   function Repeat_Text (Times : Repeat) return String is
     (case Times is
         when Once        => "",
         when Maybe       => "?",
         when Several      => "+",
         when Any_Number  => "*",
         when Twice       => "{2}",
         when Three_Times => "{3}",
         when Four_Times  => "{4}");

   function Is_Special (Item : Character) return Boolean is
     (Item in '\' | '.' | '*' | '+' | '?' | '(' | ')' | '[' | ']' | '{' | '}' | '^' | '$' | '|');

   --  Text taken as it is, whatever it holds.
   function Quoted (Text : String) return String is
      Result : Unbounded_String;
   begin
      for Item of Text loop
         if Is_Special (Item) then
            Append (Result, '\');
         end if;
         Append (Result, Item);
      end loop;
      return To_String (Result);
   end Quoted;

   --  How many bytes the character that begins at Text (At_Byte) takes.
   function Character_Length (Text : String; At_Byte : Positive) return Positive is
      Last : Positive := At_Byte;
   begin
      while Last < Text'Last and then Character'Pos (Text (Last + 1)) in 16#80# .. 16#BF# loop
         Last := Last + 1;
      end loop;
      return Last - At_Byte + 1;
   end Character_Length;

   --  The words between a One_Of's commas as alternatives, "" for none.
   function Alternatives (Words : String) return String is
      Result : Unbounded_String;
      First  : Positive := Words'First;
   begin
      while First <= Words'Last loop
         declare
            Comma : constant Natural := Ada.Strings.Fixed.Index (Words (First .. Words'Last), ",");
            Last  : constant Natural := (if Comma = 0 then Words'Last else Comma - 1);
            Word  : constant String := Ada.Strings.Fixed.Trim (Words (First .. Last), Ada.Strings.Both);
         begin
            if Word /= "" then
               if Length (Result) > 0 then
                  Append (Result, '|');
               end if;
               Append (Result, Quoted (Word));
            end if;
            exit when Comma = 0;
            First := Comma + 1;
         end;
      end loop;
      return To_String (Result);
   end Alternatives;

   --  Text as one thing a repeat after it counts whole.
   function Grouped (Text : String; Times : Repeat) return String is
     (if Times = Once then Text else "(?:" & Text & ")");

   function Block_Text (Item : Block) return String is
      Typed : constant String := To_String (Item.Text);
   begin
      case Item.Kind is
         when Literal   =>
            return
              (if Typed = "" then ""
               elsif Character_Length (Typed, Typed'First) = Typed'Length then Quoted (Typed) & Repeat_Text (Item.Times)
               else Grouped (Quoted (Typed), Item.Times) & Repeat_Text (Item.Times));
         when Digit     => return Digit_Text & Repeat_Text (Item.Times);
         when Letter    => return Letter_Text & Repeat_Text (Item.Times);
         when Separator => return Separator_Text & Repeat_Text (Item.Times);
         when Anything  => return Any_Text & Repeat_Text (Item.Times);
         when Date      => return Grouped (Date_Text (Item.Form), Item.Times) & Repeat_Text (Item.Times);
         when One_Of    =>
            declare
               Words : constant String := Alternatives (Typed);
            begin
               return (if Words = "" then "" else "(?:" & Words & ")" & Repeat_Text (Item.Times));
            end;
      end case;
   end Block_Text;

   function Expression_Of (Item : Pattern) return String is
      Result : Unbounded_String;
   begin
      for Part of Item.Blocks loop
         Append (Result, Block_Text (Part));
      end loop;
      if Length (Result) = 0 then
         return "";
      end if;
      return
        (if Item.Where in Whole | Beginning then "^" else "")
        & To_String (Result)
        & (if Item.Where in Whole | Ending then "$" else "");
   end Expression_Of;

   function Read (Expression : String; Item : out Pattern) return Boolean is
      First : Positive := Expression'First;
      Last  : Natural := Expression'Last;
      Plain : Unbounded_String;

      function Starts (With_Text : String; At_Byte : Positive) return Boolean is
        (Last - At_Byte + 1 >= With_Text'Length
         and then Expression (At_Byte .. At_Byte + With_Text'Length - 1) = With_Text);

      --  The repeat at At_Byte, and how long it is written.
      procedure Read_Repeat (At_Byte : Positive; Times : out Repeat; Size : out Natural) is
      begin
         for Candidate in Repeat range Maybe .. Repeat'Last loop
            if Starts (Repeat_Text (Candidate), At_Byte) then
               Times := Candidate;
               Size := Repeat_Text (Candidate)'Length;
               return;
            end if;
         end loop;
         Times := Once;
         Size := 0;
      end Read_Repeat;

      --  What was read of plain text so far, as a block.
      procedure End_Plain is
      begin
         if Length (Plain) > 0 then
            Item.Blocks.Append (Block'(Kind => Literal, Text => Plain, others => <>));
            Plain := Null_Unbounded_String;
         end if;
      end End_Plain;

      --  Add Part, written Size long at First, with the repeat behind it.
      procedure Add (Part : Block; Size : Positive) is
         Whole_Part : Block := Part;
         Extra      : Natural;
      begin
         End_Plain;
         Read_Repeat (First + Size, Whole_Part.Times, Extra);
         Item.Blocks.Append (Whole_Part);
         First := First + Size + Extra;
      end Add;

      --  Text inside a group taken back from Quoted, its alternatives apart
      --  by commas. Ends is the group's closing bracket, 0 for none.
      procedure Read_Group (Text : out Unbounded_String; Words : out Positive; Ends : out Natural) is
         Next : Positive := First + 3;
      begin
         Text := Null_Unbounded_String;
         Words := 1;
         Ends := 0;
         while Next <= Last loop
            if Expression (Next) = ')' then
               Ends := Next;
               return;
            elsif Expression (Next) = '|' then
               Words := Words + 1;
               Append (Text, ", ");
               Next := Next + 1;
            elsif Expression (Next) = '\' and then Next < Last and then Is_Special (Expression (Next + 1)) then
               Append (Text, Expression (Next + 1));
               Next := Next + 2;
            elsif Is_Special (Expression (Next)) then
               return;
            else
               Append (Text, Expression (Next));
               Next := Next + 1;
            end if;
         end loop;
      end Read_Group;

      --  A date at First, alone or as a group with a repeat.
      function Read_Date return Boolean is
      begin
         for Form in Date_Form loop
            if Starts (Date_Text (Form), First) then
               End_Plain;
               Item.Blocks.Append (Block'(Kind => Date, Form => Form, others => <>));
               First := First + Date_Text (Form)'Length;
               return True;
            elsif Starts ("(?:" & Date_Text (Form) & ")", First) then
               Add (Block'(Kind => Date, Form => Form, others => <>), Date_Text (Form)'Length + 4);
               return True;
            end if;
         end loop;
         return False;
      end Read_Date;
   begin
      Item := (others => <>);
      if Expression = "" then
         return True;
      end if;
      declare
         Begins : constant Boolean := Expression (First) = '^';
         --  Ends in a $ that is no character of its own.
         Slashes : Natural := 0;
      begin
         if Expression (Last) = '$' then
            while Last - 1 - Slashes >= First and then Expression (Last - 1 - Slashes) = '\' loop
               Slashes := Slashes + 1;
            end loop;
         end if;
         declare
            Ends : constant Boolean := Expression (Last) = '$' and then Slashes mod 2 = 0;
         begin
            Item.Where :=
              (if Begins and then Ends then Whole elsif Begins then Beginning elsif Ends then Ending else Anywhere);
            if Begins then
               First := First + 1;
            end if;
            if Ends then
               Last := Last - 1;
            end if;
         end;
      end;

      while First <= Last loop
         if Read_Date then
            null;
         elsif Starts (Digit_Text, First) then
            Add ((Kind => Digit, others => <>), Digit_Text'Length);
         elsif Starts (Letter_Text, First) then
            Add ((Kind => Letter, others => <>), Letter_Text'Length);
         elsif Starts (Separator_Text, First) then
            Add ((Kind => Separator, others => <>), Separator_Text'Length);
         elsif Starts (Any_Text, First) then
            Add ((Kind => Anything, others => <>), Any_Text'Length);
         elsif Starts ("(?:", First) then
            declare
               Text  : Unbounded_String;
               Words : Positive;
               Ends  : Natural;
               Times : Repeat;
               Extra : Natural;
            begin
               Read_Group (Text, Words, Ends);
               if Ends = 0 then
                  return False;
               end if;
               --  A group with one word is that text, more than once.
               Read_Repeat (Ends + 1, Times, Extra);
               Add
                 ((Kind => (if Words = 1 and then Times /= Once then Literal else One_Of), Text => Text, others => <>),
                  Ends - First + 1);
            end;
         else
            --  A character as it is. One with a repeat is a block alone.
            declare
               Slash : constant Natural := (if Expression (First) = '\' then 1 else 0);
               Size  : Positive;
               Times : Repeat;
               Extra : Natural;
            begin
               if First + Slash > Last or else Is_Special (Expression (First + Slash)) /= (Slash = 1) then
                  return False;
               end if;
               Size := Character_Length (Expression (Expression'First .. Last), First + Slash);
               Read_Repeat (First + Slash + Size, Times, Extra);
               if Times = Once then
                  Append (Plain, Expression (First + Slash .. First + Slash + Size - 1));
                  First := First + Slash + Size;
               else
                  Add
                    ((Kind => Literal,
                      Text => To_Unbounded_String (Expression (First + Slash .. First + Slash + Size - 1)),
                      others => <>),
                     Slash + Size);
               end if;
            end;
         end if;
         if Item.Blocks.Last_Index > Max_Blocks then
            return False;
         end if;
      end loop;
      End_Plain;
      --  Read is no parser of its own rules: what it found stands only where
      --  it writes the very same expression.
      return Item.Blocks.Last_Index <= Max_Blocks and then Expression_Of (Item) = Expression;
   end Read;

   function With_Expression (Item : Draft; Expression : String) return Draft is
      Blocks : Pattern;
   begin
      return Result : Draft := Item do
         Result.Expression := To_Unbounded_String (Expression);
         Result.As_Blocks := Read (Expression, Blocks);
         if Result.As_Blocks then
            Result.Blocks := Blocks;
         end if;
      end return;
   end With_Expression;

   function With_Blocks (Item : Draft; Blocks : Pattern) return Draft is
     (Blocks     => Blocks,
      As_Blocks  => True,
      Expression => To_Unbounded_String (Expression_Of (Blocks)),
      Sample     => Item.Sample);

   function Compiled (Expression : String) return Compilation is
      use type Regexp.Compile_Status;
      Built : constant Regexp.Compile_Result := Regexp.Compile (Expression, Character_Mode => Regexp.UTF_8_Mode);
   begin
      return Result : Compilation := (Built.Status, Built.Error_Offset, Expression_Holders.Empty_Holder) do
         if Built.Status = Regexp.Compile_Ok then
            Result.Expression := Expression_Holders.To_Holder (Built.Expression);
         end if;
      end return;
   end Compiled;

   function Status_Key (Status : Regexp.Compile_Status) return String is
     (case Status is
         when Regexp.Compile_Ok => "regexp.ok",
         when Regexp.Empty_Pattern => "regexp.empty",
         when Regexp.Pattern_Too_Long | Regexp.Too_Many_States | Regexp.Too_Many_Captures => "regexp.error.too_long",
         when Regexp.Invalid_Capture_Name | Regexp.Duplicate_Capture_Name => "regexp.error.name",
         when Regexp.Invalid_Escape => "regexp.error.escape",
         when Regexp.Unterminated_Class => "regexp.error.class_open",
         when Regexp.Empty_Class | Regexp.Invalid_Class_Range => "regexp.error.class",
         when Regexp.Invalid_Quantifier | Regexp.Quantifier_Without_Atom => "regexp.error.repeat",
         when Regexp.Unsupported_Syntax => "regexp.error.syntax");

   function Verdict_Of (Expression : String; Result : Compilation) return Verdict is
      use type Regexp.Compile_Status;

      --  How many characters begin up to the byte at At_Byte.
      function Character_At (At_Byte : Natural) return Natural is
      begin
         return Count : Natural := 0 do
            for Index in Expression'First .. Natural'Min (At_Byte, Expression'Last) loop
               if Character'Pos (Expression (Index)) not in 16#80# .. 16#BF# then
                  Count := Count + 1;
               end if;
            end loop;
         end return;
      end Character_At;

      function Say (Key : String; At_Byte : Natural) return Verdict is
        ((Key => To_Unbounded_String (Key), Position => Character_At (At_Byte)));

      package Places is new Ada.Containers.Vectors (Positive, Positive);
      Open  : Places.Vector;   --  the round brackets not closed yet
      Class : Natural := 0;    --  the square one being read
      Index : Positive := Expression'First;
   begin
      if Result.Status in Regexp.Compile_Ok | Regexp.Empty_Pattern then
         return (Key => To_Unbounded_String (Status_Key (Result.Status)), Position => 0);
      end if;
      --  A bracket without its other half is said where it stands: the
      --  compiler notices only at the end.
      while Index <= Expression'Last loop
         if Expression (Index) = '\' then
            Index := Index + 1;
         elsif Class > 0 then
            --  The first character of a class is one of it, a ] too.
            if Expression (Index) = ']'
              and then Index > Class + (if Expression (Class + 1) = '^' then 2 else 1)
            then
               Class := 0;
            end if;
         elsif Expression (Index) = '[' then
            Class := Index;
         elsif Expression (Index) = '(' then
            Open.Append (Index);
         elsif Expression (Index) = ')' then
            if Open.Is_Empty then
               return Say ("regexp.error.group_close", Index);
            end if;
            Open.Delete_Last;
         end if;
         Index := Index + 1;
      end loop;
      if Class > 0 then
         return Say ("regexp.error.class_open", Class);
      elsif not Open.Is_Empty then
         return Say ("regexp.error.group_open", Open.Last_Element);
      end if;
      return Say (Status_Key (Result.Status), Expression'First + Natural'Max (Result.Error_Offset, 1) - 1);
   end Verdict_Of;

   function Matches (Expression : Expression_Holders.Holder; Text : String; First, Last : out Natural) return Boolean
   is
      use type Regexp.Match_Status;
      Found : constant Regexp.Match_Result :=
        Regexp.Find_First
          (Expression.Constant_Reference, Text, (Character_Mode => Regexp.UTF_8_Mode, others => <>));
   begin
      First := Found.First;
      Last := Found.Last;
      return Found.Status = Regexp.Match_Ok;
   end Matches;

end Guikit.Regexp_Builder;
