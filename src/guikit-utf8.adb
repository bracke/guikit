with Guikit.Joined_Scripts;

package body Guikit.Utf8 is

   function Saturating_Add
     (Left  : Natural;
      Right : Natural)
      return Natural is
   begin
      if Left > Natural'Last - Right then
         return Natural'Last;
      else
         return Left + Right;
      end if;
   end Saturating_Add;

   function Is_Continuation (Value : Character) return Boolean is
      Code : constant Natural := Character'Pos (Value);
   begin
      return Code in 16#80# .. 16#BF#;
   end Is_Continuation;

   function Byte_At
     (Content : String;
      Index   : Integer)
      return Natural is
   begin
      return Character'Pos (Content (Index));
   end Byte_At;

   function Is_Required_Zero_Width_Codepoint
     (Codepoint : Natural)
      return Boolean is
   begin
      return Codepoint in 16#0300# .. 16#036F#
        or else Codepoint in 16#1AB0# .. 16#1AFF#
        or else Codepoint in 16#1DC0# .. 16#1DFF#
        or else Codepoint in 16#20D0# .. 16#20FF#
        or else Codepoint in 16#FE20# .. 16#FE2F#;
   end Is_Required_Zero_Width_Codepoint;

   function Is_Combining_Codepoint
     (Codepoint : Natural)
      return Boolean is
   begin
      return Is_Required_Zero_Width_Codepoint (Codepoint)
        --  Variation selectors (VS1-16, VS17-256).
        or else Codepoint in 16#FE00# .. 16#FE0F#
        or else Codepoint in 16#E0100# .. 16#E01EF#
        --  Common nonspacing marks of the scripts beyond Latin: Cyrillic
        --  titlo and friends, Hebrew points, Arabic harakat, Devanagari
        --  signs, Thai vowel and tone marks, and the combining kana
        --  voicing marks.
        or else Codepoint in 16#0483# .. 16#0489#
        or else Codepoint in 16#0591# .. 16#05BD#
        or else Codepoint = 16#05BF#
        or else Codepoint in 16#05C1# .. 16#05C2#
        or else Codepoint in 16#05C4# .. 16#05C5#
        or else Codepoint = 16#05C7#
        or else Codepoint in 16#0610# .. 16#061A#
        or else Codepoint in 16#064B# .. 16#065F#
        or else Codepoint = 16#0670#
        or else Codepoint in 16#06D6# .. 16#06DC#
        or else Codepoint in 16#06DF# .. 16#06E4#
        or else Codepoint in 16#06E7# .. 16#06E8#
        or else Codepoint in 16#06EA# .. 16#06ED#
        or else Codepoint in 16#0900# .. 16#0902#
        or else Codepoint = 16#093A#
        or else Codepoint = 16#093C#
        or else Codepoint in 16#0941# .. 16#0948#
        or else Codepoint = 16#094D#
        or else Codepoint in 16#0951# .. 16#0957#
        or else Codepoint in 16#0962# .. 16#0963#
        or else Codepoint = 16#0E31#
        or else Codepoint in 16#0E34# .. 16#0E3A#
        or else Codepoint in 16#0E47# .. 16#0E4E#
        or else Codepoint in 16#3099# .. 16#309A#;
   end Is_Combining_Codepoint;

   --  Zero-width joiner: binds the codepoints either side of it into one
   --  sequence (an emoji ZWJ sequence such as a family or a profession).
   Zero_Width_Joiner : constant := 16#200D#;

   --  Invisible format characters that take no cell: the zero-width space,
   --  non-joiner and joiner, the soft hyphen (shown only where a line breaks
   --  at it, which no text here does), the directional marks, embeddings and
   --  isolates, the word joiner and invisible operators, the byte-order
   --  mark, and the emoji tag characters (subdivision flags).
   function Is_Zero_Width_Format_Codepoint
     (Codepoint : Natural)
      return Boolean is
   begin
      return Codepoint = 16#AD#
        or else Codepoint in 16#200B# .. 16#200F#
        or else Codepoint in 16#202A# .. 16#202E#
        or else Codepoint in 16#2060# .. 16#2064#
        or else Codepoint in 16#2066# .. 16#2069#
        or else Codepoint = 16#FEFF#
        or else Codepoint = 16#E0001#
        or else Codepoint in 16#E0020# .. 16#E007F#;
   end Is_Zero_Width_Format_Codepoint;

   function Is_Wide_Codepoint
     (Codepoint : Natural)
      return Boolean is
   begin
      return Codepoint in 16#1100# .. 16#115F#
        or else Codepoint = 16#2329#
        or else Codepoint = 16#232A#
        or else Codepoint in 16#2E80# .. 16#A4CF#
        or else Codepoint in 16#AC00# .. 16#D7A3#
        or else Codepoint in 16#F900# .. 16#FAFF#
        or else Codepoint in 16#FE10# .. 16#FE19#
        or else Codepoint in 16#FE30# .. 16#FE6F#
        or else Codepoint in 16#FF00# .. 16#FF60#
        or else Codepoint in 16#FFE0# .. 16#FFE6#
        or else Codepoint in 16#1F300# .. 16#1FAFF#
        or else Is_Broad_Letter (Codepoint)
        --  The emoji outside that block that are pictures by default.
        or else Codepoint in 16#231A# .. 16#231B# | 16#23E9# .. 16#23EC# | 16#23F0# | 16#23F3#
          | 16#25FD# .. 16#25FE# | 16#2614# .. 16#2615# | 16#2648# .. 16#2653# | 16#267F# | 16#2693#
          | 16#26A1# | 16#26AA# .. 16#26AB# | 16#26BD# .. 16#26BE# | 16#26C4# .. 16#26C5# | 16#26CE#
          | 16#26D4# | 16#26EA# | 16#26F2# .. 16#26F3# | 16#26F5# | 16#26FA# | 16#26FD# | 16#2705#
          | 16#270A# .. 16#270B# | 16#2728# | 16#274C# | 16#274E# | 16#2753# .. 16#2755# | 16#2757#
          | 16#2795# .. 16#2797# | 16#27B0# | 16#27BF# | 16#2B1B# .. 16#2B1C# | 16#2B50# | 16#2B55#
          | 16#1F004# | 16#1F0CF# | 16#1F18E# | 16#1F191# .. 16#1F19A# | 16#1F200# .. 16#1F265#
        --  CJK Unified Ideographs Extension B onwards (plane 2) and
        --  Extension G onwards (plane 3).
        or else Codepoint in 16#20000# .. 16#2FFFD#
        or else Codepoint in 16#30000# .. 16#3FFFD#;
   end Is_Wide_Codepoint;

   function Is_Invisible_Codepoint (Codepoint : Natural) return Boolean is
     (Is_Zero_Width_Format_Codepoint (Codepoint)
      or else Codepoint in 16#FE00# .. 16#FE0F# | 16#E0100# .. 16#E01EF#);

   function Codepoint_Display_Units
     (Codepoint : Natural)
      return Natural is
   begin
      if Is_Combining_Codepoint (Codepoint) or else Is_Zero_Width_Format_Codepoint (Codepoint) then
         return 0;
      elsif Is_Wide_Codepoint (Codepoint) then
         return 2;
      else
         return 1;
      end if;
   end Codepoint_Display_Units;

   procedure Measure
     (State     : in out Measure_State;
      Codepoint : Natural;
      Units     : out Natural;
      Starts    : out Boolean)
   is
      Emoji_Presentation : constant := 16#FE0F#;

      --  A codepoint that is a picture or may be asked to be one.
      function Is_Emoji (Item : Natural) return Boolean is
        (Item in 16#1F000# .. 16#1FAFF# | 16#2190# .. 16#2BFF# | 16#3030# | 16#303D# | 16#3297# | 16#3299#
         and then not Is_Regional_Indicator (Item));

      --  Whether Codepoint is the Korean letter that goes on with the syllable
      --  Previous is in: a vowel after a consonant, a final after a vowel or
      --  after a composed syllable without one.
      function Goes_On_Syllable return Boolean is
        (case Codepoint is
            when 16#1160# .. 16#11A7# => State.Previous in 16#1100# .. 16#115F#,
            when 16#11A8# .. 16#11FF# =>
              State.Previous in 16#1160# .. 16#11A7#
              or else (State.Previous in 16#AC00# .. 16#D7A3#
                       and then (State.Previous - 16#AC00#) mod 28 = 0),
            when others               => False);

      Script : constant Natural := Natural (Joined_Scripts.Script_Of (Codepoint));

      --  The next letter or sign of a word of a joined script.
      procedure Measure_Joined is
         New_Word : constant Boolean := Script /= State.Script;
         Total    : Natural;
         Room     : Natural;
      begin
         if New_Word then
            State := (Script => Script, others => <>);
         end if;
         --  A sign with no letter to be on is drawn on a dotted circle.
         State.Parts :=
           Saturating_Add
             (State.Parts,
              Joined_Scripts.Width_Of (Codepoint, State.Previous)
              + (if New_Word and then Joined_Scripts.Is_Sign (Codepoint) then Joined_Scripts.Cell_Parts else 0));
         Starts :=
           New_Word
           or else not (Joined_Scripts.Is_Sign (Codepoint) or else Joined_Scripts.Joins_Next (State.Previous));
         --  A narrow letter may find room in the cell the one before it began.
         --  A cell is not begun for the last twelfth of a word, which is
         --  drawn that much closer.
         Room := State.Parts - Natural'Min (State.Parts / 12, Joined_Scripts.Cell_Parts / 4);
         Total :=
           Room / Joined_Scripts.Cell_Parts + (if Room mod Joined_Scripts.Cell_Parts > 0 then 1 else 0);
         Units := Total - State.Units;
         State.Units := Total;
         State.Previous := Codepoint;
      end Measure_Joined;
   begin
      if Script /= 0 then
         Measure_Joined;
         return;
      elsif State.Script /= 0 then
         if Codepoint in 16#200C# | 16#200D# then
            --  Joiners say how the letters join; U+200C that they do not.
            Units := 0;
            Starts := False;
            if Codepoint = 16#200C# then
               State.Previous := Codepoint;
            end if;
            return;
         end if;
         State := (others => <>);
      end if;

      Units := Codepoint_Display_Units (Codepoint);
      Starts := False;
      if (State.Emoji
          and then (Codepoint in 16#1F3FB# .. 16#1F3FF#
                    or else (State.Previous = Zero_Width_Joiner and then Is_Emoji (Codepoint))))
        or else Goes_On_Syllable
      then
         --  A symbol of one cell so joined is a picture of two.
         Units := (if State.Emoji and then State.Units = 1 then 1 else 0);
      elsif Codepoint = Emoji_Presentation and then State.Emoji and then State.Units = 1 then
         Units := 1;
      elsif Codepoint = 16#20E3# and then State.Key and then State.Previous = Emoji_Presentation then
         Units := 1;
      elsif State.Regional and then Is_Regional_Indicator (Codepoint) then
         State.Regional := False;
      elsif Units > 0 then
         Starts := True;
         State := (Emoji    => Is_Emoji (Codepoint),
                   Regional => Is_Regional_Indicator (Codepoint),
                   Key      => Codepoint in Character'Pos ('0') .. Character'Pos ('9')
                     | Character'Pos ('#') | Character'Pos ('*'),
                   others   => <>);
      end if;
      State.Units := Saturating_Add (State.Units, Units);
      State.Previous := Codepoint;
   end Measure;

   procedure Decode_Next_Codepoint
     (Content               : String;
      Index                 : in out Integer;
      Codepoint             : out Natural;
      Replacement_Codepoint : Natural := 16#FFFD#)
   is
      B1 : constant Natural := Byte_At (Content, Index);
      B2 : Natural := 0;
      B3 : Natural := 0;
      B4 : Natural := 0;
   begin
      if B1 <= 16#7F# then
         Codepoint := B1;
         Index := Index + 1;
      elsif B1 in 16#C2# .. 16#DF#
        and then Index <= Content'Last - 1
        and then Is_Continuation (Content (Index + 1))
      then
         B2 := Byte_At (Content, Index + 1);
         Codepoint := ((B1 mod 32) * 64) + (B2 mod 64);
         Index := Index + 2;
      elsif B1 in 16#E0# .. 16#EF#
        and then Index <= Content'Last - 2
        and then Is_Continuation (Content (Index + 1))
        and then Is_Continuation (Content (Index + 2))
      then
         B2 := Byte_At (Content, Index + 1);
         B3 := Byte_At (Content, Index + 2);
         if (B1 = 16#E0# and then B2 < 16#A0#)
           or else (B1 = 16#ED# and then B2 > 16#9F#)
         then
            Codepoint := Replacement_Codepoint;
            Index := Index + 1;
         else
            Codepoint := ((B1 mod 16) * 4096) + ((B2 mod 64) * 64) + (B3 mod 64);
            Index := Index + 3;
         end if;
      elsif B1 in 16#F0# .. 16#F4#
        and then Index <= Content'Last - 3
        and then Is_Continuation (Content (Index + 1))
        and then Is_Continuation (Content (Index + 2))
        and then Is_Continuation (Content (Index + 3))
      then
         B2 := Byte_At (Content, Index + 1);
         B3 := Byte_At (Content, Index + 2);
         B4 := Byte_At (Content, Index + 3);
         if (B1 = 16#F0# and then B2 < 16#90#)
           or else (B1 = 16#F4# and then B2 > 16#8F#)
         then
            Codepoint := Replacement_Codepoint;
            Index := Index + 1;
         else
            Codepoint :=
              ((B1 mod 8) * 262_144)
              + ((B2 mod 64) * 4096)
              + ((B3 mod 64) * 64)
              + (B4 mod 64);
            Index := Index + 4;
         end if;
      else
         Codepoint := Replacement_Codepoint;
         Index := Index + 1;
      end if;
   end Decode_Next_Codepoint;

   function Display_Units
     (Content : String)
      return Natural
   is
      Index     : Integer := Content'First;
      Units     : Natural := 0;
      Codepoint : Natural := 0;
      State     : Measure_State;
      Width     : Natural;
      Starts    : Boolean;
   begin
      while Index <= Content'Last loop
         Decode_Next_Codepoint (Content, Index, Codepoint);
         Measure (State, Codepoint, Width, Starts);
         Units := Saturating_Add (Units, Width);
      end loop;

      return Units;
   end Display_Units;

   --  Advance Index past one display cluster: the codepoint at Index, every
   --  zero-width codepoint after it (combining marks, variation selectors,
   --  invisible format characters), and -- across each zero-width joiner --
   --  the codepoint the joiner binds together with its own trailing marks, and
   --  what else Measure says is one character. Width is the cells the whole
   --  cluster takes, which is what the text renderer advances over. Truncation and caret placement
   --  step over whole clusters so neither ever lands inside an emoji ZWJ
   --  sequence or between a base and its combining mark.
   procedure Next_Cluster
     (Content : String;
      Index   : in out Integer;
      Width   : out Natural)
   is
      State : Measure_State;
   begin
      Next_Cluster (State, Content, Index, Width);
   end Next_Cluster;

   procedure Next_Cluster
     (State   : in out Measure_State;
      Content : String;
      Index   : in out Integer;
      Width   : out Natural)
   is
      Codepoint : Natural := 0;
      Joined    : Boolean;
      Peek      : Integer;
      Ahead     : Measure_State;
      Units     : Natural;
      Starts    : Boolean;
   begin
      Decode_Next_Codepoint (Content, Index, Codepoint);
      Measure (State, Codepoint, Width, Starts);
      Joined := Codepoint = Zero_Width_Joiner;
      while Index <= Content'Last loop
         Peek := Index;
         Ahead := State;
         Decode_Next_Codepoint (Content, Peek, Codepoint);
         Measure (Ahead, Codepoint, Units, Starts);
         exit when Starts and then not Joined;
         State := Ahead;
         Width := Saturating_Add (Width, Units);
         Joined := Codepoint = Zero_Width_Joiner;
         Index := Peek;
      end loop;
   end Next_Cluster;

   function Prefix_By_Units
     (Content   : String;
      Max_Units : Natural)
      return String
   is
      Index : Integer := Content'First;
      Last  : Integer := Content'First - 1;
      Units : Natural := 0;
      Width : Natural := 0;
      State : Measure_State;
   begin
      if Max_Units = 0 or else Content'Length = 0 then
         return "";
      end if;

      while Index <= Content'Last loop
         Next_Cluster (State, Content, Index, Width);
         exit when Saturating_Add (Units, Width) > Max_Units;
         Units := Saturating_Add (Units, Width);
         Last := Index - 1;
      end loop;

      if Last < Content'First then
         return "";
      end if;

      return Content (Content'First .. Last);
   end Prefix_By_Units;

   function Fit_With_Ellipsis
     (Content   : String;
      Max_Units : Natural)
      return String
   is
      --  U+2026 HORIZONTAL ELLIPSIS, the truncation affordance.
      Ellipsis : constant String := Encode (16#2026#);
   begin
      if Max_Units = 0 then
         return "";
      elsif Display_Units (Content) <= Max_Units then
         return Content;
      elsif Max_Units < 2 then
         return Prefix_By_Units (Content, Max_Units);
      end if;

      declare
         Prefix  : constant String := Prefix_By_Units (Content, Max_Units - 1);
         Trimmed : constant String :=
           (if Prefix'Length > 0
              and then (Prefix (Prefix'Last) = '.' or else Prefix (Prefix'Last) = ' ')
            then Prefix (Prefix'First .. Prefix'Last - 1)
            else Prefix);
      begin
         if Trimmed = "" then
            return Prefix_By_Units (Content, Max_Units);
         end if;
         return Trimmed & Ellipsis;
      end;
   end Fit_With_Ellipsis;

   function Display_Units_Before
     (Content : String;
      Cursor  : Natural)
      return Natural
   is
      Limit : constant Natural := Natural'Min (Cursor, Content'Length);
      Index : Integer := Content'First;
      Units : Natural := 0;
      Width : Natural := 0;
      State : Measure_State;
   begin
      if Limit = 0 then
         return 0;
      end if;

      --  Whole clusters: a cursor inside one measures to its end, so a caret
      --  never sits inside an emoji ZWJ sequence.
      while Index <= Content'Last and then Natural (Index - Content'First) < Limit loop
         Next_Cluster (State, Content, Index, Width);
         Units := Saturating_Add (Units, Width);
      end loop;

      return Units;
   end Display_Units_Before;

   function Is_Whitespace_Separator_Codepoint
     (Codepoint : Natural)
      return Boolean is
   begin
      return Codepoint = Character'Pos (' ')
        or else Codepoint = 9
        or else Codepoint = 10
        or else Codepoint = 11
        or else Codepoint = 12
        or else Codepoint = 13
        or else Codepoint = 16#85#
        or else Codepoint = 16#00A0#
        or else Codepoint = 16#1680#
        or else Codepoint in 16#2000# .. 16#200A#
        or else Codepoint = 16#2028#
        or else Codepoint = 16#2029#
        or else Codepoint = 16#202F#
        or else Codepoint = 16#205F#
        or else Codepoint = 16#3000#;
   end Is_Whitespace_Separator_Codepoint;

   --  Whether the byte at Index is a continuation byte of a well-formed
   --  sequence that starts before it (the 85 of "Å", C3 85), rather than a
   --  stray byte of its own.
   function Inside_Sequence
     (Content : String;
      Index   : Integer)
      return Boolean
   is
      Lead      : Integer := Index - 1;
      Next      : Integer;
      Ignored   : Natural;
   begin
      --  A sequence is at most four bytes, so its lead is at most three back.
      while Lead >= Content'First and then Index - Lead <= 3 loop
         if not Is_Continuation (Content (Lead)) then
            Next := Lead;
            Decode_Next_Codepoint (Content, Next, Ignored);
            return Next > Index;
         end if;
         Lead := Lead - 1;
      end loop;
      return False;
   end Inside_Sequence;

   function Whitespace_Separator_Length
     (Content  : String;
      Position : Natural)
      return Natural
   is
      Index     : constant Natural := Content'First + Position;
      Next      : Integer := Index;
      Codepoint : Natural := 0;
   begin
      if Position >= Content'Length then
         return 0;
      elsif Byte_At (Content, Index) = 16#85# then
         --  A stray C1 next-line byte (legacy Latin-1 text) is not a valid
         --  UTF-8 start, so it is a one-byte separator of its own. The same
         --  byte as the tail of a well-formed sequence -- the second byte of
         --  "Å" (C3 85), "х" (D1 85), "ą" (C4 85), or of many CJK characters
         --  -- is part of that letter, not whitespace.
         return (if Inside_Sequence (Content, Index) then 0 else 1);
      end if;

      Decode_Next_Codepoint
        (Content,
         Next,
         Codepoint,
         Replacement_Codepoint => 16#110000#);
      if Is_Whitespace_Separator_Codepoint (Codepoint) then
         return Natural (Next - Index);
      end if;

      return 0;
   end Whitespace_Separator_Length;

   function Byte_Offset_For_Display_Column
     (Content : String;
      Column  : Natural)
      return Natural
   is
      Index  : Integer := Content'First;
      Units  : Natural := 0;
      Width  : Natural := 0;
      Offset : Natural := 0;
      State  : Measure_State;
   begin
      if Column = 0 then
         return 0;
      end if;

      while Index <= Content'Last loop
         Offset := Natural (Index - Content'First);
         exit when Units >= Column;
         Next_Cluster (State, Content, Index, Width);
         if Width > 0 and then Saturating_Add (Units, Width) > Column then
            return Offset;
         end if;
         Units := Saturating_Add (Units, Width);
         Offset := Natural (Index - Content'First);
      end loop;

      return Offset;
   end Byte_Offset_For_Display_Column;

   function Is_Valid
     (Content : String)
      return Boolean
   is
      Invalid_Codepoint : constant Natural := 16#110000#;
      Index             : Integer := Content'First;
      Codepoint         : Natural := 0;
   begin
      while Index <= Content'Last loop
         Decode_Next_Codepoint
           (Content,
            Index,
            Codepoint,
            Replacement_Codepoint => Invalid_Codepoint);
         if Codepoint = Invalid_Codepoint then
            return False;
         end if;
      end loop;

      return True;
   end Is_Valid;

   function Encode (Codepoint : Natural) return String is
      function Byte (Value : Natural) return Character is (Character'Val (Value));
   begin
      if (Codepoint >= 16#D800# and then Codepoint <= 16#DFFF#)
        or else Codepoint > 16#10FFFF#
      then
         return "";
      elsif Codepoint <= 16#7F# then
         return String'(1 => Byte (Codepoint));
      elsif Codepoint <= 16#7FF# then
         return Byte (16#C0# + Codepoint / 16#40#)
           & Byte (16#80# + Codepoint mod 16#40#);
      elsif Codepoint <= 16#FFFF# then
         return Byte (16#E0# + Codepoint / 16#1000#)
           & Byte (16#80# + (Codepoint / 16#40#) mod 16#40#)
           & Byte (16#80# + Codepoint mod 16#40#);
      else
         return Byte (16#F0# + Codepoint / 16#40000#)
           & Byte (16#80# + (Codepoint / 16#1000#) mod 16#40#)
           & Byte (16#80# + (Codepoint / 16#40#) mod 16#40#)
           & Byte (16#80# + Codepoint mod 16#40#);
      end if;
   end Encode;

end Guikit.Utf8;
